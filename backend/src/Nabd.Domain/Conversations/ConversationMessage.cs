namespace Nabd.Domain.Conversations;

public enum MessageRole { Patient, Assistant, System }

/// <summary>Text is for patients and EmergencyGuidance for the system. The rest are AI replies.</summary>
public enum MessageKind { Text, Question, Assessment, OutOfScope, NoKnowledge, EmergencyGuidance }

/// <summary>A passage the AI used. Doctors see it beside the reply.</summary>
public sealed class MessageSource(string specialtyKey, string fileName, string excerpt)
{
    public string SpecialtyKey { get; private set; } = specialtyKey;
    public string FileName { get; private set; } = fileName;
    public string Excerpt { get; private set; } = excerpt;
}

/// <summary>One line of the transcript. Never edited or deleted.</summary>
public sealed class ConversationMessage : TenantEntity
{
    private readonly List<MessageSource> _sources = [];

    private ConversationMessage() { }

    internal ConversationMessage(
        Guid conversationId, int sequence, MessageRole role, MessageKind kind, string? text, Guid? medicalFileId, Guid? clientMessageId,
        Guid? inReplyToId, IEnumerable<MessageSource> sources, DateTime sentAt)
    {
        (ConversationId, Sequence, Role, Kind, Content) = (conversationId, sequence, role, kind, text);
        (MedicalFileId, ClientMessageId, InReplyToId, SentAt) = (medicalFileId, clientMessageId, inReplyToId, sentAt);
        _sources.AddRange(sources);
    }

    public Guid ConversationId { get; private set; }

    /// <summary>Position in the conversation, from 1.</summary>
    public int Sequence { get; private set; }
    public MessageRole Role { get; private set; }
    public MessageKind Kind { get; private set; }
    public string? Content { get; private set; }
    public Guid? MedicalFileId { get; private set; }
    public Guid? ClientMessageId { get; private set; }

    /// <summary>The patient message an AI reply answers. Each message has at most one answer.</summary>
    public Guid? InReplyToId { get; private set; }
    public DateTime SentAt { get; private set; }
    public IReadOnlyCollection<MessageSource> Sources => _sources;

    /// <summary>An AI assessment is for the doctor. The patient gets the reviewed response instead.</summary>
    public bool IsVisibleToPatient => Kind != MessageKind.Assessment;
}
