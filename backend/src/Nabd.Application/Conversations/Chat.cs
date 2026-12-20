using FluentValidation;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Nabd.Application.Access;
using Nabd.Domain.Common;
using Nabd.Domain.Conversations;
using Nabd.Domain.Records;
using Nabd.Domain.Tenants;

namespace Nabd.Application.Conversations;

public sealed record AttachmentDto(Guid Id, string FileName, string ContentType, long SizeBytes);
public sealed record ChatMessageDto(Guid Id, Guid? ClientMessageId, MessageRole Role, MessageKind Kind, string? Text, AttachmentDto? Attachment, DateTime SentAt);

public sealed record ConversationSummaryDto(
    Guid Id, string SpecialtyKey, string SpecialtyNameEn, string SpecialtyNameAr, ConversationStatus Status, bool IsEmergency, DateTime LastActivityAt, DateTime? EndedAt);

/// <summary>
/// A conversation as the patient sees it. An AI assessment is left out and only shown as <see cref="HasAssessment"/>,
/// and <see cref="ResponseForPatient"/> is empty until a doctor decides.
/// </summary>
public sealed record ConversationDto(
    Guid Id, string SpecialtyKey, string SpecialtyNameEn, string SpecialtyNameAr, Language Language, ConversationStatus Status, bool IsEmergency, bool HasAssessment,
    DateTime LastActivityAt, DateTime? EndedAt, string? ResponseForPatient, IReadOnlyCollection<ChatMessageDto> Messages);

/// <summary>When <see cref="AiAvailable"/> is false, the message is saved but has no answer. Send it again with the same clientMessageId to retry.</summary>
public sealed record SentMessageDto(bool AiAvailable, ConversationDto Conversation);

internal static class ConversationErrors
{
    public static readonly Error NotFound = Error.NotFound("conversation.not_found", "Conversation not found.");
    public static readonly Error AttachmentNotFound = Error.NotFound("attachment.not_found", "Attachment not found. Upload it again.");
    public static readonly Error Ended = Error.Conflict("conversation.ended", "This conversation has ended. Start a new one.");
}

public sealed record StartConversationCommand(string SpecialtyKey, Language Language = Language.Ar) : IRequest<Result<ConversationDto>>;
public sealed record ListConversationsQuery : IRequest<Result<ConversationSummaryDto[]>>;
public sealed record GetConversationQuery(Guid Id) : IRequest<Result<ConversationDto>>;
public sealed record EndConversationCommand(Guid Id) : IRequest<Result<ConversationDto>>, IRetryOnConflict;
public sealed record SendMessageCommand(Guid ConversationId, Guid ClientMessageId, string? Text, Guid? AttachmentId) : IRequest<Result<SentMessageDto>>;

/// <summary>Step 1 of sending: save the message and check it for an emergency. The answer is the message's id, or nothing when no AI reply is needed.</summary>
public sealed record StoreMessageCommand(Guid ConversationId, Guid ClientMessageId, string? Text, Guid? AttachmentId) : IRequest<Result<StoredMessage>>, IRetryOnConflict;
public sealed record StoredMessage(Guid MessageId, bool NeedsReply);

/// <summary>Step 3 of sending: save the AI's reply, unless the conversation ended in the meantime.</summary>
public sealed record StoreReplyCommand(Guid ConversationId, Guid MessageId, AiReply Reply) : IRequest<Result>, IRetryOnConflict;

public sealed class StartConversationValidator : AbstractValidator<StartConversationCommand>
{
    public StartConversationValidator() => RuleFor(x => x.SpecialtyKey).NotEmpty().MaximumLength(TextLength.Key);
}

public sealed class SendMessageValidator : AbstractValidator<SendMessageCommand>
{
    public SendMessageValidator() => RuleFor(x => x.ClientMessageId).NotEmpty();
}

public sealed class ConversationsHandler(INabdDb db, AccessRules access, TimeProvider clock) :
    IRequestHandler<StartConversationCommand, Result<ConversationDto>>,
    IRequestHandler<ListConversationsQuery, Result<ConversationSummaryDto[]>>,
    IRequestHandler<GetConversationQuery, Result<ConversationDto>>,
    IRequestHandler<EndConversationCommand, Result<ConversationDto>>
{
    private DateTime Now => clock.GetUtcNow().UtcDateTime;

    public async Task<Result<ConversationDto>> Handle(StartConversationCommand c, CancellationToken ct)
    {
        var specialty = await db.Specialties.FirstOrDefaultAsync(s => s.Key == c.SpecialtyKey && s.IsActive, ct);
        if (specialty is null) return Error.NotFound("specialty.not_found", "Specialty not found.");
        var started = Conversation.Start((await access.OwnPatientIdAsync(ct))!.Value, specialty, c.Language, Now);
        if (started.IsFailure) return started.Error;
        db.Conversations.Add(started.Value);
        await db.SaveChangesAsync(ct);
        return ToDto(started.Value, []);
    }

    /// <summary>Conversations without any message are left out.</summary>
    public async Task<Result<ConversationSummaryDto[]>> Handle(ListConversationsQuery q, CancellationToken ct) =>
        await (await access.ConversationsAsync(ct)).AsNoTracking().Where(c => c.MessageCount > 0).OrderByDescending(c => c.LastActivityAt).ThenBy(c => c.Id)
            .Select(c => new ConversationSummaryDto(c.Id, c.SpecialtyKey, c.SpecialtyName.En, c.SpecialtyName.Ar, c.Status, c.EmergencyRaisedAt != null, c.LastActivityAt, c.EndedAt))
            .ToArrayAsync(ct);

    public async Task<Result<ConversationDto>> Handle(GetConversationQuery q, CancellationToken ct)
    {
        var conversation = await (await access.ConversationsAsync(ct)).AsNoTracking().Include(c => c.Messages).Include(c => c.Review).FirstOrDefaultAsync(c => c.Id == q.Id, ct);
        if (conversation is null) return ConversationErrors.NotFound;
        var fileIds = conversation.Messages.Where(m => m.MedicalFileId != null).Select(m => m.MedicalFileId!.Value).ToArray();
        var files = fileIds.Length == 0 ? [] : await db.MedicalFiles.AsNoTracking().Where(f => fileIds.Contains(f.Id))
            .Select(f => new AttachmentDto(f.Id, f.FileName, f.ContentType, f.SizeBytes)).ToArrayAsync(ct);
        return ToDto(conversation, files);
    }

    public async Task<Result<ConversationDto>> Handle(EndConversationCommand c, CancellationToken ct)
    {
        var conversation = await (await access.ConversationsAsync(ct)).Include(x => x.Messages).FirstOrDefaultAsync(x => x.Id == c.Id, ct);
        if (conversation is null) return ConversationErrors.NotFound;
        var ended = conversation.End(Now);
        if (ended.IsFailure) return ended.Error;
        await db.SaveChangesAsync(ct);
        return await Handle(new GetConversationQuery(c.Id), ct);
    }

    private static ConversationDto ToDto(Conversation c, AttachmentDto[] files) => new(
        c.Id, c.SpecialtyKey, c.SpecialtyName.En, c.SpecialtyName.Ar, c.Language, c.Status, c.EmergencyRaisedAt is not null,
        c.Messages.Any(m => !m.IsVisibleToPatient), c.LastActivityAt, c.EndedAt, c.Review?.ResponseForPatient,
        [.. c.Messages.Where(m => m.IsVisibleToPatient).OrderBy(m => m.Sequence)
            .Select(m => new ChatMessageDto(m.Id, m.ClientMessageId, m.Role, m.Kind, m.Content, files.FirstOrDefault(f => f.Id == m.MedicalFileId), m.SentAt))]);
}

public sealed class SendMessageHandler(
    INabdDb db, AccessRules access, ISender sender, IAiAssistant ai, IFileStorage storage, EmergencyAlerts emergencies, TimeProvider clock, ILogger<SendMessageHandler> logger) :
    IRequestHandler<SendMessageCommand, Result<SentMessageDto>>,
    IRequestHandler<StoreMessageCommand, Result<StoredMessage>>,
    IRequestHandler<StoreReplyCommand, Result>
{
    private DateTime Now => clock.GetUtcNow().UtcDateTime;

    public async Task<Result<SentMessageDto>> Handle(SendMessageCommand c, CancellationToken ct)
    {
        var stored = await sender.Send(new StoreMessageCommand(c.ConversationId, c.ClientMessageId, c.Text, c.AttachmentId), ct);
        if (stored.IsFailure) return stored.Error;
        var answered = !stored.Value.NeedsReply || await AskAiAsync(c.ConversationId, stored.Value.MessageId);
        var conversation = await sender.Send(new GetConversationQuery(c.ConversationId), ct);
        return conversation.IsFailure ? conversation.Error : new SentMessageDto(answered, conversation.Value);
    }

    public async Task<Result<StoredMessage>> Handle(StoreMessageCommand c, CancellationToken ct)
    {
        var conversation = await LoadAsync(c.ConversationId, ct);
        if (conversation is null) return ConversationErrors.NotFound;
        var isNew = conversation.Messages.All(m => m.ClientMessageId != c.ClientMessageId);
        if (isNew && c.AttachmentId is { } fileId && !await CanAttachAsync(conversation, fileId, ct)) return ConversationErrors.AttachmentNotFound;

        var added = conversation.AddPatientMessage(c.Text, c.AttachmentId, c.ClientMessageId, Now);
        if (added.IsFailure) return added.Error;
        if (isNew)
        {
            var check = EmergencyRules.Check(added.Value.Content, conversation.Language);
            if (check.Urgency == Urgency.Emergency)
            {
                var raised = await emergencies.RaiseAsync(conversation, check.Signs, ct);
                if (raised.IsFailure) return raised.Error;
            }
            else conversation.RaiseUrgency(check.Urgency);

            await db.SaveChangesAsync(ct);
        }

        return new StoredMessage(added.Value.Id, conversation.Status == ConversationStatus.InProgress && !conversation.IsAnswered(added.Value.Id));
    }

    public async Task<Result> Handle(StoreReplyCommand c, CancellationToken ct)
    {
        var conversation = await LoadAsync(c.ConversationId, ct);
        if (conversation is null) return ConversationErrors.NotFound;
        if (conversation.Status != ConversationStatus.InProgress || conversation.IsAnswered(c.MessageId)) return Result.Success();

        var r = c.Reply;
        var result = r.Urgency == Urgency.Emergency
            ? await emergencies.RaiseAsync(conversation, r.WarningSigns, ct)
            : conversation.AddAiReply(r.Text, r.Kind, [.. r.Sources.Select(s => new MessageSource(conversation.SpecialtyKey, s.FileName, s.Excerpt))], Now, c.MessageId);
        if (result.IsFailure) return result;
        conversation.RaiseUrgency(r.Urgency);
        await db.SaveChangesAsync(ct);
        return Result.Success();
    }

    /// <summary>Not stopped when the patient closes the page, so an emergency the AI finds is never lost. The AI client has its own time limit.</summary>
    private async Task<bool> AskAiAsync(Guid conversationId, Guid messageId)
    {
        db.ChangeTracker.Clear();
        var conversation = (await LoadAsync(conversationId, default))!;
        var reply = await ai.ReplyAsync(await RequestAsync(conversation, conversation.Messages.Single(m => m.Id == messageId)), default);
        if (reply.IsFailure) return false;

        // An emergency counts even when the rest of the reply cannot be used, because only NABD's own fixed advice is shown.
        if (reply.Value.Urgency != Urgency.Emergency)
        {
            if (reply.Value.Sources.Any(s => s.SpecialtyId != conversation.SpecialtyId))
            {
                logger.LogError("The AI used another specialty's documents in conversation {Id}. The whole reply was discarded.", conversationId);
                return false;
            }

            if (reply.Value is { Kind: MessageKind.Assessment, Sources.Count: 0 })
            {
                logger.LogError("The AI sent an assessment without any source in conversation {Id}. It was discarded.", conversationId);
                return false;
            }
        }

        db.ChangeTracker.Clear();
        var saved = await sender.Send(new StoreReplyCommand(conversationId, messageId, reply.Value));
        if (saved.IsFailure) logger.LogError("An AI reply in conversation {Id} could not be used ({Code}).", conversationId, saved.Error.Code);
        return saved.IsSuccess;
    }

    private async Task<AiChatRequest> RequestAsync(Conversation c, ConversationMessage message)
    {
        var english = c.Language == Language.En;
        var media = message.MedicalFileId is { } id ? await ReadMediaAsync(id) : null;
        var current = new List<string>();
        if (message.Content is not null) current.Add(message.Content);
        if (message.MedicalFileId is not null && media is null)
            current.Add(english ? "(The patient attached a file that only the doctor can open.)" : "(أرفق المريض ملفًا لا يمكن لغير الطبيب فتحه.)");
        var text = string.Join('\n', current);
        if (text.Length > TextLength.Long) text = message.Content!;

        // Messages the AI missed while it was unavailable go along, newest first, as long as they fit.
        foreach (var missed in c.UnansweredUpTo(message).Where(m => m.Id != message.Id && m.Content is not null).Reverse())
        {
            if (missed.Content!.Length + 1 + text.Length > TextLength.Long) break;
            text = $"{missed.Content}\n{text}";
        }

        return new(c.Id, c.PatientId, c.SpecialtyId, english ? c.SpecialtyName.En : c.SpecialtyName.Ar, c.QdrantCollectionName, message.Id, english ? "en" : "ar", text, media);
    }

    /// <summary>Images and voice notes. Videos and PDF files are for the doctor only.</summary>
    private async Task<AiMedia?> ReadMediaAsync(Guid fileId)
    {
        var file = await db.MedicalFiles.AsNoTracking().SingleAsync(f => f.Id == fileId);
        AiMediaType? type = file.ContentType.Split('/')[0] switch { "image" => AiMediaType.Image, "audio" => AiMediaType.Voice, _ => null };
        if (type is null) return null;
        await using var stream = await storage.OpenAsync(file.StorageKey, default);
        if (stream is null) return null;
        using var bytes = new MemoryStream();
        await stream.CopyToAsync(bytes);
        return new(type.Value, file.ContentType, bytes.ToArray());
    }

    /// <summary>The file must be the patient's own, uploaded for this specialty, and not sent before.</summary>
    private async Task<bool> CanAttachAsync(Conversation c, Guid fileId, CancellationToken ct) =>
        await db.MedicalFiles.AnyAsync(f => f.Id == fileId && f.PatientId == c.PatientId && f.SpecialtyId == c.SpecialtyId && f.Kind == MedicalFileKind.ChatAttachment, ct)
        && !await db.Conversations.AnyAsync(x => x.Messages.Any(m => m.MedicalFileId == fileId), ct);

    private async Task<Conversation?> LoadAsync(Guid id, CancellationToken ct) =>
        await (await access.ConversationsAsync(ct)).Include(x => x.Messages).FirstOrDefaultAsync(x => x.Id == id, ct);
}
