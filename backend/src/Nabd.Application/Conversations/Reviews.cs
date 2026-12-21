using FluentValidation;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Nabd.Application.Access;
using Nabd.Domain.Common;
using Nabd.Domain.Conversations;
using Nabd.Domain.Engagement;
using Nabd.Domain.Payments;
using Nabd.Domain.Tenants;

namespace Nabd.Application.Conversations;

public sealed record ReviewDecisionDto(ReviewDecision Action, Guid DoctorId, DateTime At, string? Reason);
public sealed record ReviewSourceDto(string FileName, string Excerpt);

/// <summary>
/// An AI Review item, for doctors only. <see cref="AiResponse"/> is what the AI wrote for the patient and never changes;
/// <see cref="EditedResponse"/> is the doctor's own text. <see cref="Messages"/> is empty in the list and complete for one item.
/// </summary>
public sealed record ReviewDto(
    Guid ConversationId, Guid PatientId, string PatientNameEn, string PatientNameAr, string SpecialtyKey, string SpecialtyNameEn, string SpecialtyNameAr,
    ConversationStatus Status, Urgency Urgency, bool IsEmergency, DateTime EndedAt, bool HasAiSummary,
    string? Summary, string? Assessment, string? AiResponse,
    IReadOnlyCollection<string> Symptoms, IReadOnlyCollection<string> MedicalHistory, IReadOnlyCollection<string> Answers, IReadOnlyCollection<string> Measurements,
    IReadOnlyCollection<string> Recommendations, IReadOnlyCollection<string> WarningSigns,
    string? EditedResponse, ReviewDecisionDto? Decision, Guid? AppointmentId, DateTime? AcknowledgedAt, string RowVersion,
    IReadOnlyCollection<ChatMessageDto> Messages, IReadOnlyCollection<ReviewSourceDto> Sources);

/// <summary>The signed-in doctor's review items: waiting ones first, the most urgent and then the oldest at the top.</summary>
public sealed record ListReviewsQuery(ConversationStatus? Status = null) : IRequest<Result<ReviewDto[]>>;
public sealed record GetReviewQuery(Guid ConversationId) : IRequest<Result<ReviewDto>>;

/// <summary><see cref="RowVersion"/> is the value the doctor last read. A changed item is refused, so two doctors never both decide.</summary>
public abstract record ReviewActionCommand(Guid ConversationId, string RowVersion) : IRequest<Result<ReviewDto>>;
public sealed record ConfirmReviewCommand(Guid ConversationId, string RowVersion) : ReviewActionCommand(ConversationId, RowVersion);
public sealed record EditReviewCommand(Guid ConversationId, string RowVersion, string Response) : ReviewActionCommand(ConversationId, RowVersion);
public sealed record RequestAppointmentCommand(Guid ConversationId, string RowVersion, string Reason) : ReviewActionCommand(ConversationId, RowVersion);

/// <summary>Asks the AI for the summaries this clinic is still missing. Run per clinic by a background job.</summary>
public sealed record SummariseConversationsCommand : IRequest<int>;

/// <summary>A summary n8n posted back on its own. Applied once per idempotency key.</summary>
public sealed record ApplyAiSummaryCommand(string IdempotencyKey, Guid ConversationId, Guid SpecialtyId, AiSummaryReply Reply) : IRequest<Result>, IRetryOnConflict;

internal static class ReviewErrors
{
    public static readonly Error NotFound = Error.NotFound("review.not_found", "Review not found.");
    public static readonly Error Stale = Error.Conflict("review.stale", "Another doctor has updated this review. Reload and try again.");
}

public sealed class ReviewActionValidator : AbstractValidator<ReviewActionCommand>
{
    public ReviewActionValidator() => RuleFor(x => x.RowVersion).NotEmpty().MaximumLength(64);
}

public sealed class ReviewsHandler(INabdDb db, AccessRules access, TimeProvider clock) :
    IRequestHandler<ListReviewsQuery, Result<ReviewDto[]>>,
    IRequestHandler<GetReviewQuery, Result<ReviewDto>>,
    IRequestHandler<ConfirmReviewCommand, Result<ReviewDto>>,
    IRequestHandler<EditReviewCommand, Result<ReviewDto>>,
    IRequestHandler<RequestAppointmentCommand, Result<ReviewDto>>
{
    private DateTime Now => clock.GetUtcNow().UtcDateTime;

    public async Task<Result<ReviewDto[]>> Handle(ListReviewsQuery q, CancellationToken ct)
    {
        var mine = (await access.ConversationsAsync(ct)).AsNoTracking().Include(c => c.Review).Where(c => c.Review != null);
        if (q.Status is { } status) mine = mine.Where(c => c.Status == status);
        var rows = await (from c in mine
                          join p in db.Patients on c.PatientId equals p.Id
                          orderby c.Status != ConversationStatus.PendingDoctorReview, c.Urgency descending, c.EndedAt, c.Id
                          select new { Conversation = c, Patient = p }).Take(200).ToListAsync(ct);
        return rows.Select(r => ToDto(r.Conversation, r.Patient.Name, [], [])).ToArray();
    }

    public async Task<Result<ReviewDto>> Handle(GetReviewQuery q, CancellationToken ct)
    {
        var row = await (from c in (await access.ConversationsAsync(ct)).AsNoTracking().Include(c => c.Review).Include(c => c.Messages)
                         where c.Id == q.ConversationId && c.Review != null
                         join p in db.Patients on c.PatientId equals p.Id
                         select new { Conversation = c, Patient = p }).FirstOrDefaultAsync(ct);
        if (row is null) return ReviewErrors.NotFound;
        var fileIds = row.Conversation.Messages.Where(m => m.MedicalFileId != null).Select(m => m.MedicalFileId!.Value).ToArray();
        var files = fileIds.Length == 0 ? [] : await db.MedicalFiles.AsNoTracking().Where(f => fileIds.Contains(f.Id))
            .Select(f => new AttachmentDto(f.Id, f.FileName, f.ContentType, f.SizeBytes)).ToArrayAsync(ct);
        return ToDto(row.Conversation, row.Patient.Name, row.Conversation.Messages, files);
    }

    public Task<Result<ReviewDto>> Handle(ConfirmReviewCommand c, CancellationToken ct) => DecideAsync(c, (conversation, doctor) => conversation.ConfirmAiResponse(doctor, Now), ct);
    public Task<Result<ReviewDto>> Handle(EditReviewCommand c, CancellationToken ct) => DecideAsync(c, (conversation, doctor) => conversation.EditAiResponse(doctor, c.Response, Now), ct);
    public Task<Result<ReviewDto>> Handle(RequestAppointmentCommand c, CancellationToken ct) => DecideAsync(c, (conversation, doctor) => conversation.RequestAppointment(doctor, c.Reason, Now), ct);

    /// <summary>The decision and the patient's notification are saved together, so the patient always hears about it.</summary>
    private async Task<Result<ReviewDto>> DecideAsync(ReviewActionCommand c, Func<Conversation, Domain.Doctors.Doctor, Result> decide, CancellationToken ct)
    {
        var conversation = await (await access.ConversationsAsync(ct)).Include(x => x.Review).FirstOrDefaultAsync(x => x.Id == c.ConversationId && x.Review != null, ct);
        var doctorId = await access.OwnDoctorIdAsync(ct);
        if (conversation is null || doctorId is null) return ReviewErrors.NotFound;
        if (!SameVersion(conversation.RowVersion, c.RowVersion)) return ReviewErrors.Stale;
        var doctor = await db.Doctors.Include(d => d.Specialties).SingleAsync(d => d.Id == doctorId, ct);

        var decided = decide(conversation, doctor);
        if (decided.IsFailure) return decided.Error;
        var patientUser = await db.Patients.Where(p => p.Id == conversation.PatientId).Select(p => p.UserId).SingleAsync(ct);
        db.Notifications.Add(Notification.ForReview(conversation, patientUser).Value);
        await db.SaveChangesAsync(ct);
        return await Handle(new GetReviewQuery(c.ConversationId), ct);
    }

    private static bool SameVersion(byte[] current, string sent)
    {
        try
        {
            return current.AsSpan().SequenceEqual(Convert.FromBase64String(sent));
        }
        catch (FormatException)
        {
            return false;
        }
    }

    private static ReviewDto ToDto(Conversation c, LocalizedText patient, IEnumerable<ConversationMessage> messages, AttachmentDto[] files)
    {
        var r = c.Review!;
        var ordered = messages.OrderBy(m => m.Sequence).ToArray();
        return new(
            c.Id, c.PatientId, patient.En, patient.Ar, c.SpecialtyKey, c.SpecialtyName.En, c.SpecialtyName.Ar,
            c.Status, c.Urgency, c.EmergencyRaisedAt is not null, c.EndedAt!.Value, r.HasAiSummary,
            r.Overview, r.PreliminaryAssessment, r.OriginalAiResponse,
            r.Symptoms, r.MedicalHistory, r.Answers, r.Measurements, r.Recommendations, r.WarningSigns,
            r.EditedResponse, r.Decision is { } d ? new(d, r.ReviewedByDoctorId!.Value, r.ReviewedAt!.Value, r.DecisionReason) : null,
            c.AppointmentId, c.EmergencyAcknowledgedAt, Convert.ToBase64String(c.RowVersion),
            [.. ordered.Select(m => new ChatMessageDto(m.Id, m.ClientMessageId, m.Role, m.Kind, m.Content, files.FirstOrDefault(f => f.Id == m.MedicalFileId), m.SentAt))],
            [.. ordered.SelectMany(m => m.Sources).Select(s => new ReviewSourceDto(s.FileName, s.Excerpt)).DistinctBy(s => (s.FileName, s.Excerpt))]);
    }
}

/// <summary>
/// Gets the AI Review summary from n8n after a conversation ends. The doctor can decide without it, so a failure is only logged
/// and tried again later, at most <see cref="ConversationReview.MaxSummaryAttempts"/> times.
/// </summary>
public sealed class AiSummaryHandler(INabdDb db, IAiAssistant ai, TimeProvider clock, ILogger<AiSummaryHandler> logger) :
    IRequestHandler<SummariseConversationsCommand, int>,
    IRequestHandler<ApplyAiSummaryCommand, Result>
{
    private const int Batch = 10;

    public async Task<int> Handle(SummariseConversationsCommand c, CancellationToken ct)
    {
        var now = clock.GetUtcNow().UtcDateTime;
        var retryBefore = now - ConversationReview.SummaryRetryAfter;
        var due = await db.Conversations.Include(x => x.Review).Include(x => x.Messages)
            .Where(x => x.Status == ConversationStatus.PendingDoctorReview && x.Review!.Overview == null
                && x.Review.SummaryAttempts < ConversationReview.MaxSummaryAttempts && (x.Review.SummaryRequestedAt == null || x.Review.SummaryRequestedAt <= retryBefore))
            .OrderBy(x => x.EndedAt).Take(Batch).ToListAsync(ct);
        due = due.Where(x => x.TryStartAiSummary(now)).ToList();
        if (due.Count == 0) return 0;
        // Claimed first, so a second server running this job skips them.
        await db.SaveChangesAsync(ct);

        var done = 0;
        foreach (var conversation in due)
        {
            var english = conversation.Language == Language.En;
            var reply = await ai.SummariseAsync(new AiSummaryRequest(
                conversation.Id, conversation.PatientId, conversation.SpecialtyId, english ? conversation.SpecialtyName.En : conversation.SpecialtyName.Ar, english ? "en" : "ar",
                [.. conversation.Messages.OrderBy(m => m.Sequence).Where(m => m.Content != null)
                    .Select(m => new AiTranscriptLine(m.Role.ToString().ToLowerInvariant(), m.Content!, m.SentAt))]), ct);
            if (reply.IsFailure) continue;
            if (Apply(conversation, conversation.SpecialtyId, reply.Value).IsSuccess) done++;
        }

        await db.SaveChangesAsync(ct);
        return done;
    }

    public async Task<Result> Handle(ApplyAiSummaryCommand c, CancellationToken ct)
    {
        if (await db.ProcessedWebhooks.AnyAsync(w => w.Provider == WebhookProvider.N8n && w.IdempotencyKey == c.IdempotencyKey, ct)) return Result.Success();
        var key = ProcessedWebhook.Record(WebhookProvider.N8n, c.IdempotencyKey);
        if (key.IsFailure) return key.Error;
        var conversation = await db.Conversations.Include(x => x.Review).FirstOrDefaultAsync(x => x.Id == c.ConversationId, ct);
        if (conversation is null) return ConversationErrors.NotFound;
        var applied = Apply(conversation, c.SpecialtyId, c.Reply);
        // A summary that arrives after the doctor decided is simply not needed any more.
        if (applied.IsFailure && applied.Error.Code != "review.not_pending") return applied;
        db.ProcessedWebhooks.Add(key.Value);
        await db.SaveChangesAsync(ct);
        return Result.Success();
    }

    private Result Apply(Conversation conversation, Guid specialtyId, AiSummaryReply reply)
    {
        if (specialtyId != conversation.SpecialtyId || reply.Sources.Any(s => s.SpecialtyId != conversation.SpecialtyId))
        {
            logger.LogError("The AI summary for conversation {Id} used another specialty's documents. It was discarded.", conversation.Id);
            return Error.Conflict("conversation.specialty_leak", "The AI summary used another specialty's documents and was discarded.");
        }

        var attached = conversation.AttachAiSummary(reply.Summary, reply.Urgency, [.. reply.Sources.Select(s => new MessageSource(conversation.SpecialtyKey, s.FileName, s.Excerpt))]);
        if (attached.IsFailure) logger.LogWarning("The AI summary for conversation {Id} was not used ({Code}).", conversation.Id, attached.Error.Code);
        return attached;
    }
}
