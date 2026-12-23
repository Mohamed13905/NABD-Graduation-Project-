using Nabd.Domain.Conversations;

namespace Nabd.Domain.Engagement;

public enum NotificationKind { ConversationReviewed, AppointmentRequested, AppointmentUpdated, PaymentUpdated, EmergencyAlert, DirectMessage, RecordUpdated, PhysioUpdated }

public sealed record NotificationCreated(Guid NotificationId, Guid UserId) : IDomainEvent;

/// <summary>A message for exactly one user.</summary>
public sealed class Notification : TenantAggregate
{
    private Notification() { }

    public Guid UserId { get; private set; }
    public NotificationKind Kind { get; private set; }
    public LocalizedText Body { get; private set; } = null!;
    public Guid? ConversationId { get; private set; }
    public Guid? AppointmentId { get; private set; }
    public DateTime? ReadAt { get; private set; }

    public static Notification Create(Guid userId, NotificationKind kind, LocalizedText body, Guid? conversationId = null, Guid? appointmentId = null)
    {
        var n = new Notification { UserId = userId, Kind = kind, Body = body, ConversationId = conversationId, AppointmentId = appointmentId };
        n.Raise(new NotificationCreated(n.Id, userId));
        return n;
    }

    /// <summary>Tells the patient what the doctor decided. The text never includes the AI's original answer.</summary>
    public static Result<Notification> ForReview(Conversation conversation, Guid patientUserId)
    {
        if (conversation.Review?.Decision is not { } decision) return Error.Conflict("review.not_decided", "The doctor has not decided yet.");
        var kind = decision == ReviewDecision.RequestPatientAppointment ? NotificationKind.AppointmentRequested : NotificationKind.ConversationReviewed;
        return Create(patientUserId, kind, ReviewTexts.For(decision), conversation.Id);
    }

    public void MarkRead(DateTime now) => ReadAt ??= now;
}

/// <summary>Fixed wording for the three doctor decisions.</summary>
public static class ReviewTexts
{
    public const string Confirmed =
        "Your conversation has been reviewed by the doctor. The doctor has confirmed the information and guidance provided by NABD AI.";
    public const string Edited =
        "Your conversation has been reviewed by the doctor. Please find the doctor's updated response below.";
    public const string AppointmentRequired =
        "After reviewing your conversation, the doctor recommends scheduling an appointment to evaluate your condition. "
        + "Please proceed to the appointment booking section to select a suitable date and time.";

    public static LocalizedText For(ReviewDecision decision) => decision switch
    {
        ReviewDecision.ConfirmAiResponse => LocalizedText.Create(Confirmed,
            "راجع الطبيب محادثتك، وأكّد المعلومات والإرشادات التي قدّمها نبض AI.").Value,
        ReviewDecision.EditAiResponse => LocalizedText.Create(Edited,
            "راجع الطبيب محادثتك. ستجد رد الطبيب المُحدَّث بالأسفل.").Value,
        ReviewDecision.RequestPatientAppointment => LocalizedText.Create(AppointmentRequired,
            "بعد مراجعة محادثتك، يوصي الطبيب بحجز موعد لتقييم حالتك. انتقل إلى قسم حجز المواعيد لاختيار التاريخ والوقت المناسبين.").Value,
        _ => throw new ArgumentOutOfRangeException(nameof(decision)),
    };
}

/// <summary>A message between a patient and a doctor. It has no connection to NABD AI Chat.</summary>
public sealed class DirectMessage : TenantEntity
{
    private DirectMessage() { }

    public Guid PatientId { get; private set; }
    public Guid DoctorId { get; private set; }
    public bool IsFromDoctor { get; private set; }
    /// <summary>Empty when the message is only a file.</summary>
    public string Content { get; private set; } = null!;
    public Guid? MedicalFileId { get; private set; }
    public DateTime SentAt { get; private set; }
    /// <summary>When the recipient's browser first had the message.</summary>
    public DateTime? DeliveredAt { get; private set; }
    public DateTime? ReadAt { get; private set; }

    /// <summary>The caller must first check that the doctor treats this patient, and that the sender uploaded the file for this patient.</summary>
    public static Result<DirectMessage> Send(Guid patientId, Guid doctorId, bool isFromDoctor, string? content, DateTime now, Guid? medicalFileId = null)
    {
        var clean = Text.Clean(content);
        if (clean is null && medicalFileId is null) return Error.Validation("message.empty", "Write a message.");
        if (clean?.Length > TextLength.Long) return Error.Validation("message.length", $"A message can have at most {TextLength.Long} characters.");
        return new DirectMessage
        {
            PatientId = patientId, DoctorId = doctorId, IsFromDoctor = isFromDoctor, Content = clean ?? "", MedicalFileId = medicalFileId, SentAt = now,
        };
    }

    public void MarkDelivered(DateTime now) => DeliveredAt ??= now;

    /// <summary>A message that was read was also delivered.</summary>
    public void MarkRead(DateTime now)
    {
        MarkDelivered(now);
        ReadAt ??= now;
    }
}

/// <summary>A public health article by a doctor. Without a specialty it is general preventive care.</summary>
public sealed class Article : TenantAggregate
{
    public const int MaxBodyLength = 20_000;
    public const int MaxCoverBytes = 1024 * 1024;
    public static readonly IReadOnlyCollection<string> CoverTypes = ["image/jpeg", "image/png", "image/webp"];

    private Article() { }

    public Guid AuthorDoctorId { get; private set; }
    public Guid? SpecialtyId { get; private set; }
    public LocalizedText Title { get; private set; } = null!;
    public LocalizedText Body { get; private set; } = null!;
    public DateTime PublishedAt { get; private set; }

    /// <summary>Where the cover image is stored. A new image gets a new key, so its address changes too.</summary>
    public string? CoverKey { get; private set; }
    public string? CoverContentType { get; private set; }

    public static Result<Article> Publish(Guid authorDoctorId, Guid? specialtyId, LocalizedText title, LocalizedText body, DateTime now)
    {
        if (body.En.Length > MaxBodyLength || body.Ar.Length > MaxBodyLength)
            return Error.Validation("article.length", $"An article can have at most {MaxBodyLength} characters.");
        return new Article { AuthorDoctorId = authorDoctorId, SpecialtyId = specialtyId, Title = title, Body = body, PublishedAt = now };
    }

    public Result Edit(Guid? specialtyId, LocalizedText title, LocalizedText body)
    {
        if (body.En.Length > MaxBodyLength || body.Ar.Length > MaxBodyLength)
            return Error.Validation("article.length", $"An article can have at most {MaxBodyLength} characters.");
        (SpecialtyId, Title, Body) = (specialtyId, title, body);
        return Result.Success();
    }

    /// <summary>Returns the key of the image it replaces, so the caller can delete it.</summary>
    public string? SetCover(string contentType)
    {
        var old = CoverKey;
        (CoverKey, CoverContentType) = (Guid.NewGuid().ToString("N"), contentType);
        return old;
    }
}
