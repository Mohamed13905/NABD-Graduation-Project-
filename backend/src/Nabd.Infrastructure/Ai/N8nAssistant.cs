using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using Nabd.Application.Conversations;
using Nabd.Domain.Common;
using Nabd.Domain.Conversations;

namespace Nabd.Infrastructure.Ai;

public sealed class N8nSettings
{
    /// <summary>Such as https://your-name.app.n8n.cloud. The client adds /webhook/nabd/... itself.</summary>
    public string BaseUrl { get; init; } = "";
    public string WebhookSecret { get; init; } = "";

    /// <summary>n8n Cloud itself gives up after about 100 seconds.</summary>
    public int TimeoutSeconds { get; init; } = 60;

    public bool IsConfigured => BaseUrl.Length > 0 && WebhookSecret.Length > 0;

    /// <summary>Plain http would send patient messages unencrypted, so it is only for this machine.</summary>
    public bool IsValid => TimeoutSeconds is > 0 and <= 300 && (IsConfigured
        ? Uri.TryCreate(BaseUrl, UriKind.Absolute, out var url) && (url.Scheme == Uri.UriSchemeHttps || (url.Scheme == Uri.UriSchemeHttp && url.IsLoopback))
        : BaseUrl.Length == 0 && WebhookSecret.Length == 0);
}

/// <summary>Calls the Final_RAG_NABD workflow. The payloads are in docs/contracts/rag.md.</summary>
public sealed class N8nAssistant(HttpClient http, IOptions<N8nSettings> options, ILogger<N8nAssistant> logger) : IAiAssistant
{
    public const string SecretHeader = "X-NABD-Webhook-Secret";

    private static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web);
    private static readonly Error Unavailable = Error.Unavailable("ai.unavailable", "The AI assistant is not available now.");
    private static readonly Dictionary<string, MessageKind> Kinds = new()
    {
        ["question"] = MessageKind.Question, ["assessment"] = MessageKind.Assessment, ["out_of_scope"] = MessageKind.OutOfScope,
        ["no_knowledge"] = MessageKind.NoKnowledge, ["emergency_guidance"] = MessageKind.EmergencyGuidance,
    };
    private static readonly Dictionary<string, Urgency> Urgencies = new()
    {
        ["routine"] = Urgency.Routine, ["urgent"] = Urgency.Urgent, ["emergency"] = Urgency.Emergency,
    };

    public async Task<Result<AiReply>> ReplyAsync(AiChatRequest r, CancellationToken ct)
    {
        if (!options.Value.IsConfigured) return Unavailable;
        var answer = await PostAsync<ChatAnswer>("/webhook/nabd/chat", new
        {
            r.ConversationId, r.PatientId, r.SpecialtyId, r.SpecialtyName, r.QdrantCollectionName, r.MessageId, r.Language, r.Message,
            Media = r.Media is null ? null : new { Type = r.Media.Type == AiMediaType.Voice ? "voice" : "image", MimeType = r.Media.ContentType, Base64 = r.Media.Content },
        }, ct);
        if (answer is null) return Unavailable;
        if (answer.ConversationId != r.ConversationId || answer.SpecialtyId != r.SpecialtyId
            || !Kinds.TryGetValue(answer.Kind ?? "", out var kind) || !Urgencies.TryGetValue(answer.Urgency ?? "", out var urgency) || string.IsNullOrWhiteSpace(answer.Reply))
        {
            logger.LogError("n8n's answer in conversation {Id} does not follow the contract.", r.ConversationId);
            return Unavailable;
        }

        return new AiReply(kind, kind == MessageKind.EmergencyGuidance ? Urgency.Emergency : urgency, answer.Reply, answer.WarningSigns ?? [],
            [.. (answer.Sources ?? []).Select(s => new AiSource(s.SpecialtyId, s.FileName ?? "", s.Excerpt ?? ""))]);
    }

    /// <summary>Asks for the review item and waits for it, without a callback address, so n8n never has to reach this server.</summary>
    public async Task<Result<AiSummaryReply>> SummariseAsync(AiSummaryRequest r, CancellationToken ct)
    {
        if (!options.Value.IsConfigured) return Unavailable;
        var answer = await PostAsync<CaseSummary>("/webhook/nabd/end-conversation", new
        {
            r.ConversationId, r.PatientId, r.SpecialtyId, r.SpecialtyName, r.Language,
            Transcript = r.Transcript.Select(t => new { t.Role, t.Text, t.At }),
        }, ct);
        if (answer is null) return Unavailable;
        if (answer.ConversationId != r.ConversationId || answer.SpecialtyId != r.SpecialtyId)
        {
            logger.LogError("n8n's summary for conversation {Id} does not follow the contract.", r.ConversationId);
            return Unavailable;
        }

        return ToReply(answer) is { } reply ? reply : Unavailable;
    }

    /// <summary>Turns n8n's review item into a summary. Nothing when the AI could not write one.</summary>
    public static AiSummaryReply? ToReply(CaseSummary s) =>
        s.HasAiSummary && !string.IsNullOrWhiteSpace(s.Overview) && Urgencies.TryGetValue(s.Urgency ?? "routine", out var urgency)
            ? new AiSummaryReply(
                new AiSummary(s.Overview, s.PreliminaryAssessment ?? "", s.ResponseForPatient ?? "", s.Symptoms ?? [], s.MedicalHistory ?? [], s.Answers ?? [],
                    s.Measurements ?? [], s.Recommendations ?? [], s.WarningSigns ?? []),
                urgency, [.. (s.Sources ?? []).Select(x => new AiSource(x.SpecialtyId, x.FileName ?? "", x.Excerpt ?? ""))])
            : null;

    private async Task<T?> PostAsync<T>(string path, object body, CancellationToken ct) where T : class
    {
        try
        {
            using var request = new HttpRequestMessage(HttpMethod.Post, path) { Content = JsonContent.Create(body, options: Json) };
            request.Headers.Add(SecretHeader, options.Value.WebhookSecret);
            using var response = await http.SendAsync(request, ct);
            if (response.IsSuccessStatusCode) return await response.Content.ReadFromJsonAsync<T>(Json, ct);
            // The body may repeat what the patient wrote, so only the status is logged.
            logger.LogError("n8n answered {Status} to {Path}. 403 means a wrong secret, and 404 that the workflow is not active.", (int)response.StatusCode, path);
        }
        catch (Exception e) when (e is HttpRequestException or JsonException or NotSupportedException || (e is OperationCanceledException && !ct.IsCancellationRequested))
        {
            logger.LogError("Calling n8n at {Path} failed: {Reason}.", path, e is OperationCanceledException ? "it took too long" : e.GetType().Name);
        }

        return null;
    }

    private sealed record ChatAnswer(Guid ConversationId, Guid SpecialtyId, string? Kind, string? Urgency, string? Reply, string[]? WarningSigns, Source[]? Sources);
    public sealed record Source(Guid SpecialtyId, string? FileName, string? Excerpt);

    /// <summary>The review item from end-conversation, answered directly or posted back to the callback address.</summary>
    public sealed record CaseSummary(
        Guid ConversationId, Guid SpecialtyId, bool HasAiSummary, string? Overview, string? PreliminaryAssessment, string? ResponseForPatient,
        string[]? Symptoms, string[]? MedicalHistory, string[]? Answers, string[]? Measurements, string[]? Recommendations, string[]? WarningSigns,
        string? Urgency, Source[]? Sources);
}
