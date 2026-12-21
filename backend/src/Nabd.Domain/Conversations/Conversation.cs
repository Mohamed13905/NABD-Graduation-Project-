using Nabd.Domain.Appointments;
using Nabd.Domain.Catalogue;
using Nabd.Domain.Doctors;
using Nabd.Domain.Tenants;

namespace Nabd.Domain.Conversations;

/// <summary>Stored and sent in snake case, such as pending_doctor_review.</summary>
public enum ConversationStatus
{
    InProgress, PendingDoctorReview, Confirmed, Edited, AppointmentRequired, AppointmentPending, AppointmentConfirmed,
}

/// <summary>Ordered from least to most urgent.</summary>
public enum Urgency { Routine, Urgent, Emergency }
public enum EndReason { Patient, Emergency }

public sealed record ConversationEnded(Guid ConversationId, Guid SpecialtyId) : IDomainEvent;
public sealed record EmergencyRaised(Guid ConversationId, Guid PatientId, Guid SpecialtyId) : IDomainEvent;
public sealed record EmergencyAcknowledged(Guid ConversationId, Guid SpecialtyId) : IDomainEvent;
public sealed record ConversationStatusChanged(Guid ConversationId, Guid PatientId, Guid SpecialtyId, ConversationStatus Status) : IDomainEvent;

/// <summary>
/// One patient's chat with NABD AI in one specialty. The specialty and its Qdrant collection are copied at the start
/// and have no way to change. Another specialty needs a new conversation. Conversations are never deleted.
/// </summary>
public sealed class Conversation : TenantAggregate
{
    private static readonly Error Ended = Error.Conflict("conversation.ended", "This conversation has ended. Start a new one.");
    private readonly List<ConversationMessage> _messages = [];

    private Conversation() { }

    public Guid PatientId { get; private set; }
    public Guid SpecialtyId { get; private set; }
    public string SpecialtyKey { get; private set; } = null!;
    public LocalizedText SpecialtyName { get; private set; } = null!;
    public string QdrantCollectionName { get; private set; } = null!;
    public string? RagConfigurationKey { get; private set; }
    public Language Language { get; private set; }
    public ConversationStatus Status { get; private set; }
    public Urgency Urgency { get; private set; }
    public int MessageCount { get; private set; }
    public DateTime LastActivityAt { get; private set; }
    public DateTime? EndedAt { get; private set; }
    public EndReason? EndReason { get; private set; }

    public DateTime? EmergencyRaisedAt { get; private set; }
    public DateTime? EmergencyEscalatedAt { get; private set; }
    public DateTime? EmergencyAcknowledgedAt { get; private set; }
    public Guid? EmergencyAcknowledgedByUserId { get; private set; }

    /// <summary>The current visit booked because of this conversation.</summary>
    public Guid? AppointmentId { get; private set; }

    public IReadOnlyCollection<ConversationMessage> Messages => _messages;

    /// <summary>Created when the conversation ends.</summary>
    public ConversationReview? Review { get; private set; }

    public static Result<Conversation> Start(Guid patientId, Specialty specialty, Language language, DateTime now)
    {
        if (!specialty.IsActive || !specialty.IsAiEnabled || specialty.QdrantCollectionName is not { } collection)
            return Error.Conflict("conversation.ai_unavailable", "AI chat is not available for this specialty.");
        return new Conversation
        {
            PatientId = patientId,
            SpecialtyId = specialty.Id,
            SpecialtyKey = specialty.Key,
            SpecialtyName = specialty.Name,
            QdrantCollectionName = collection,
            RagConfigurationKey = specialty.RagConfigurationKey,
            Language = language,
            LastActivityAt = now,
        };
    }

    /// <summary>A repeated <paramref name="clientMessageId"/> returns the stored message, so a retry cannot post twice.</summary>
    public Result<ConversationMessage> AddPatientMessage(string? text, Guid? medicalFileId, Guid clientMessageId, DateTime now)
    {
        if (_messages.FirstOrDefault(m => m.ClientMessageId == clientMessageId) is { } existing) return existing;
        if (Status != ConversationStatus.InProgress) return Ended;
        text = Text.Clean(text);
        if (text is null && medicalFileId is null) return Error.Validation("message.empty", "Write a message or attach a file.");
        if (text?.Length > TextLength.Long) return Error.Validation("message.length", $"A message can have at most {TextLength.Long} characters.");
        return Append(new ConversationMessage(Id, MessageCount + 1, MessageRole.Patient, MessageKind.Text, text, medicalFileId, clientMessageId, null, [], now));
    }

    /// <summary>
    /// Adds an AI reply. A reply with any source from another specialty is refused whole.
    /// A reply that arrives after the conversation ended is refused too. A second reply to the same message returns the first one.
    /// </summary>
    public Result<ConversationMessage> AddAiReply(string text, MessageKind kind, IReadOnlyCollection<MessageSource> sources, DateTime now, Guid? inReplyToId = null)
    {
        if (inReplyToId is not null && _messages.FirstOrDefault(m => m.InReplyToId == inReplyToId) is { } existing) return existing;
        if (Status != ConversationStatus.InProgress) return Ended;
        if (kind is MessageKind.Text or MessageKind.EmergencyGuidance) return Error.Validation("message.kind", "This is not an AI reply type.");
        if (Text.Clean(text) is not { } clean) return Error.Validation("message.empty", "The AI reply is empty.");
        if (sources.Any(s => s.SpecialtyKey != SpecialtyKey))
            return Error.Conflict("conversation.specialty_leak", "The AI reply used another specialty's documents and was discarded.");
        return Append(new ConversationMessage(Id, MessageCount + 1, MessageRole.Assistant, kind, clean, null, null, inReplyToId, sources, now));
    }

    /// <summary>Urgency only ever goes up. Raising it to Emergency is done by <see cref="RaiseEmergency"/>.</summary>
    public void RaiseUrgency(Urgency urgency)
    {
        if (urgency < Urgency.Emergency && urgency > Urgency) Urgency = urgency;
    }

    /// <summary>
    /// What the patient has written since the last AI reply, oldest first. After the AI was unavailable, this is more than the last message.
    /// </summary>
    public IReadOnlyCollection<ConversationMessage> UnansweredUpTo(ConversationMessage message)
    {
        var answered = _messages.Where(m => m.InReplyToId is not null && m.Sequence < message.Sequence).Select(m => m.Sequence).DefaultIfEmpty().Max();
        return [.. _messages.Where(m => m.Role == MessageRole.Patient && m.Sequence > answered && m.Sequence <= message.Sequence).OrderBy(m => m.Sequence)];
    }

    public bool IsAnswered(Guid messageId) => _messages.Any(m => m.InReplyToId == messageId);

    public Result End(DateTime now)
    {
        if (Status != ConversationStatus.InProgress) return Ended;
        if (_messages.All(m => m.Role != MessageRole.Patient))
            return Error.Validation("conversation.empty", "Describe your symptoms before ending the conversation.");
        Close(Conversations.EndReason.Patient, now);
        return Result.Success();
    }

    /// <summary>
    /// Shows the emergency advice at once, stops the chat and sends it to the doctors.
    /// It needs no AI answer, so it also works when n8n is down.
    /// </summary>
    public Result RaiseEmergency(string guidance, IEnumerable<string> warningSigns, DateTime now)
    {
        if (Status != ConversationStatus.InProgress) return Ended;
        if (Text.Clean(guidance) is not { } clean) return Error.Validation("emergency.guidance", "Emergency advice is required.");
        Append(new ConversationMessage(Id, MessageCount + 1, MessageRole.System, MessageKind.EmergencyGuidance, clean, null, null, null, [], now));
        (Urgency, EmergencyRaisedAt) = (Urgency.Emergency, now);
        Close(Conversations.EndReason.Emergency, now);
        Review!.AddWarningSigns(warningSigns);
        Raise(new EmergencyRaised(Id, PatientId, SpecialtyId));
        return Result.Success();
    }

    /// <summary>Someone on the staff has seen the emergency. This is not a review decision.</summary>
    public Result AcknowledgeEmergency(Guid userId, DateTime now)
    {
        if (EmergencyRaisedAt is null) return Error.Conflict("emergency.none", "This conversation has no emergency.");
        if (EmergencyAcknowledgedAt is not null) return Result.Success();
        (EmergencyAcknowledgedAt, EmergencyAcknowledgedByUserId) = (now, userId);
        Raise(new EmergencyAcknowledged(Id, SpecialtyId));
        return Result.Success();
    }

    /// <summary>Records the second alert, sent when nobody answered in time. True only once.</summary>
    public bool TryEscalateEmergency(TimeSpan waitingTime, DateTime now)
    {
        if (EmergencyRaisedAt is not { } raised || EmergencyAcknowledgedAt is not null || EmergencyEscalatedAt is not null || now < raised + waitingTime)
            return false;
        EmergencyEscalatedAt = now;
        return true;
    }

    /// <summary>Saves the AI summary after the conversation ended. It cannot replace one a doctor already used.</summary>
    public Result AttachAiSummary(AiSummary summary, Urgency urgency, IReadOnlyCollection<MessageSource> sources)
    {
        if (Review is null || Status != ConversationStatus.PendingDoctorReview)
            return Error.Conflict("review.not_pending", "This conversation is not waiting for review.");
        if (sources.Any(s => s.SpecialtyKey != SpecialtyKey))
            return Error.Conflict("conversation.specialty_leak", "The AI summary used another specialty's documents and was discarded.");
        Review.SetSummary(summary);
        if (urgency > Urgency) Urgency = urgency;
        return Result.Success();
    }

    /// <summary>
    /// Claims the next try at asking the AI for a summary. True when one is due: the review has none yet, fewer than
    /// <see cref="ConversationReview.MaxSummaryAttempts"/> tries were made, and the last one was long enough ago.
    /// </summary>
    public bool TryStartAiSummary(DateTime now)
    {
        if (Review is not { HasAiSummary: false } review || Status != ConversationStatus.PendingDoctorReview) return false;
        if (review.SummaryAttempts >= ConversationReview.MaxSummaryAttempts) return false;
        if (review.SummaryRequestedAt is { } last && now < last + ConversationReview.SummaryRetryAfter) return false;
        review.MarkSummaryRequested(now);
        return true;
    }

    public Result AssignReviewer(Doctor doctor)
    {
        if (!doctor.IsActive) return DoctorErrors.Inactive;
        if (!doctor.PractisesIn(SpecialtyId)) return DoctorErrors.WrongSpecialty;
        if (Review is null || Status != ConversationStatus.PendingDoctorReview)
            return Error.Conflict("review.not_pending", "This conversation is not waiting for review.");
        Review.AssignTo(doctor.Id);
        return Result.Success();
    }

    /// <summary>Doctors in this specialty may open it, unless it is assigned to someone else.</summary>
    public bool CanBeReviewedBy(Doctor doctor) =>
        doctor.IsActive && doctor.PractisesIn(SpecialtyId) && Review is not null
        && (Review.AssignedDoctorId is null || Review.AssignedDoctorId == doctor.Id);

    /// <summary>Doctor action 1: the AI response is correct as written.</summary>
    public Result ConfirmAiResponse(Doctor doctor, DateTime now)
    {
        var check = CheckReview(doctor);
        if (check.IsFailure) return check;
        if (Review!.OriginalAiResponse is null)
            return Error.Conflict("review.no_ai_response", "There is no AI response to confirm. Write a response or request an appointment.");
        Review.Decide(ReviewDecision.ConfirmAiResponse, doctor.Id, null, null, now);
        SetStatus(ConversationStatus.Confirmed);
        return Result.Success();
    }

    /// <summary>Doctor action 2: the patient gets this text only. The original is kept for the record.</summary>
    public Result EditAiResponse(Doctor doctor, string editedResponse, DateTime now)
    {
        var check = CheckReview(doctor);
        if (check.IsFailure) return check;
        if (Text.Clean(editedResponse) is not { } clean) return Error.Validation("review.response", "Write the response for the patient.");
        if (clean.Length > TextLength.Long) return Error.Validation("review.response", $"A response can have at most {TextLength.Long} characters.");
        if (clean == Review!.OriginalAiResponse) return Error.Validation("review.unchanged", "Change the response before sending it, or confirm the AI response.");
        Review.Decide(ReviewDecision.EditAiResponse, doctor.Id, clean, null, now);
        SetStatus(ConversationStatus.Edited);
        return Result.Success();
    }

    /// <summary>Doctor action 3: the patient should come in.</summary>
    public Result RequestAppointment(Doctor doctor, string reason, DateTime now)
    {
        var check = CheckReview(doctor);
        if (check.IsFailure) return check;
        if (Text.Clean(reason) is not { } clean) return Error.Validation("review.reason", "Enter the reason for the appointment.");
        if (clean.Length > TextLength.Long) return Error.Validation("review.reason", $"A reason can have at most {TextLength.Long} characters.");
        Review!.Decide(ReviewDecision.RequestPatientAppointment, doctor.Id, null, clean, now);
        SetStatus(ConversationStatus.AppointmentRequired);
        return Result.Success();
    }

    /// <summary>The patient chose a time, which is held but not yet confirmed.</summary>
    public Result LinkAppointment(Appointment appointment)
    {
        if (Status != ConversationStatus.AppointmentRequired)
            return Error.Conflict("conversation.no_appointment_request", "This conversation is not waiting for a booking.");
        if (appointment.ConversationId != Id || appointment.PatientId != PatientId || appointment.SpecialtyId != SpecialtyId)
            return Error.Validation("conversation.appointment_mismatch", "This appointment does not belong to the conversation.");
        if (appointment.Status != AppointmentStatus.Held)
            return Error.Conflict("conversation.appointment_not_held", "Choose a free time first.");
        AppointmentId = appointment.Id;
        SetStatus(ConversationStatus.AppointmentPending);
        return Result.Success();
    }

    /// <summary>Updates the status after the linked appointment was confirmed, cancelled or expired.</summary>
    public Result SyncAppointment(Appointment appointment)
    {
        if (AppointmentId != appointment.Id)
            return Error.Validation("conversation.appointment_mismatch", "This appointment does not belong to the conversation.");
        switch (appointment.Status)
        {
            case AppointmentStatus.Confirmed when Status == ConversationStatus.AppointmentPending:
                SetStatus(ConversationStatus.AppointmentConfirmed);
                break;
            case AppointmentStatus.Cancelled or AppointmentStatus.Expired:
                // The doctor still wants to see the patient, so they can book again.
                AppointmentId = null;
                SetStatus(ConversationStatus.AppointmentRequired);
                break;
        }

        return Result.Success();
    }

    private Result CheckReview(Doctor doctor)
    {
        if (!doctor.IsActive) return DoctorErrors.Inactive;
        if (!doctor.PractisesIn(SpecialtyId)) return DoctorErrors.WrongSpecialty;
        if (Review is null || Status != ConversationStatus.PendingDoctorReview)
            return Error.Conflict("review.not_pending", "This conversation is not waiting for review.");
        return CanBeReviewedBy(doctor) ? Result.Success() : Error.Forbidden("review.assigned", "This review is assigned to another doctor.");
    }

    private ConversationMessage Append(ConversationMessage message)
    {
        _messages.Add(message);
        (MessageCount, LastActivityAt) = (message.Sequence, message.SentAt);
        return message;
    }

    private void Close(EndReason reason, DateTime now)
    {
        (EndedAt, EndReason, LastActivityAt) = (now, reason, now);
        Review = new ConversationReview(Id);
        SetStatus(ConversationStatus.PendingDoctorReview);
        Raise(new ConversationEnded(Id, SpecialtyId));
    }

    private void SetStatus(ConversationStatus status)
    {
        Status = status;
        Raise(new ConversationStatusChanged(Id, PatientId, SpecialtyId, status));
    }
}
