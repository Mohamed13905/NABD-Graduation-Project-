using Nabd.Domain.Common;
using Nabd.Domain.Conversations;

namespace Nabd.Application.Conversations;

public enum AiMediaType { Voice, Image }
public sealed record AiMedia(AiMediaType Type, string ContentType, byte[] Content);

/// <summary>Ids only. The patient's name, phone and email never leave the backend.</summary>
public sealed record AiChatRequest(
    Guid ConversationId, Guid PatientId, Guid SpecialtyId, string SpecialtyName, string QdrantCollectionName, Guid MessageId,
    string Language, string Message, AiMedia? Media);

public sealed record AiSource(Guid SpecialtyId, string FileName, string Excerpt);
public sealed record AiReply(MessageKind Kind, Urgency Urgency, string Text, IReadOnlyCollection<string> WarningSigns, IReadOnlyCollection<AiSource> Sources);

/// <summary>The n8n workflow. A failure means no answer now, and the same message may be sent again.</summary>
/// <summary>One line of the transcript sent with a summary request. Role is patient, assistant or system.</summary>
public sealed record AiTranscriptLine(string Role, string Text, DateTime At);

/// <summary>Ids only, as for chat. The transcript holds the patient's own words, never their name or contact details.</summary>
public sealed record AiSummaryRequest(
    Guid ConversationId, Guid PatientId, Guid SpecialtyId, string SpecialtyName, string Language, IReadOnlyCollection<AiTranscriptLine> Transcript);

public sealed record AiSummaryReply(AiSummary Summary, Urgency Urgency, IReadOnlyCollection<AiSource> Sources);

public interface IAiAssistant
{
    Task<Result<AiReply>> ReplyAsync(AiChatRequest request, CancellationToken ct);

    /// <summary>The review item for an ended conversation. A failure means no summary now; ask again later.</summary>
    Task<Result<AiSummaryReply>> SummariseAsync(AiSummaryRequest request, CancellationToken ct);
}

/// <summary>Keeps the bytes of uploaded files. Keys are random and never come from the user.</summary>
public interface IFileStorage
{
    Task SaveAsync(string key, Stream content, CancellationToken ct);

    /// <summary>Nothing if the file is gone.</summary>
    Task<Stream?> OpenAsync(string key, CancellationToken ct);
    Task DeleteAsync(string key);
}
