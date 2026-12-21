using System.Collections.Concurrent;
using System.Net;
using System.Net.Http.Json;
using System.Text.Json;

namespace Nabd.WebApi.Tests;

/// <summary>Stands in for the n8n workflow. Each test chooses the answer for its own conversations, so tests do not disturb each other.</summary>
internal sealed class FakeN8n : HttpMessageHandler
{
    public const string Secret = "n8n-test-secret";

    private readonly ConcurrentDictionary<Guid, Func<JsonElement, Task<HttpResponseMessage>>> _answers = new();
    private readonly ConcurrentDictionary<Guid, object> _summaries = new();
    public ConcurrentQueue<JsonElement> Requests { get; } = new();
    public ConcurrentQueue<JsonElement> SummaryRequests { get; } = new();

    /// <summary>The review item n8n sends when this conversation ends. Without one, n8n answers 503.</summary>
    public void Summarise(Guid conversation, object reviewItem) => _summaries[conversation] = reviewItem;

    public void Answer(Guid conversation, Func<JsonElement, Task<HttpResponseMessage>> answer) => _answers[conversation] = answer;
    public void Answer(Guid conversation, HttpStatusCode status) => Answer(conversation, _ => Task.FromResult(new HttpResponseMessage(status)));

    /// <summary>A valid answer. Sources name the specialty they came from.</summary>
    public void Answer(Guid conversation, string kind, string reply, string urgency = "routine", Guid? sourceSpecialty = null, bool withSource = false, string[]? signs = null) =>
        Answer(conversation, r => Task.FromResult(Reply(r, kind, reply, urgency, sourceSpecialty, withSource, signs)));

    public static HttpResponseMessage Reply(
        JsonElement request, string kind, string reply, string urgency = "routine", Guid? sourceSpecialty = null, bool withSource = false, string[]? signs = null) =>
        new(HttpStatusCode.OK)
        {
            Content = JsonContent.Create(new
            {
                conversationId = request.GetProperty("conversationId"), messageId = request.GetProperty("messageId"), specialtyId = request.GetProperty("specialtyId"),
                status = "in_progress", kind, urgency, reply, warningSigns = signs ?? [], safetyFilterApplied = false,
                sources = withSource || sourceSpecialty is not null
                    ? new object[] { new { specialtyId = sourceSpecialty ?? request.GetProperty("specialtyId").GetGuid(), documentId = "d", fileName = "guide.pdf", excerpt = "A passage" } } : [],
            }),
        };

    public JsonElement[] For(Guid conversation) => [.. Requests.Where(r => r.GetProperty("conversationId").GetGuid() == conversation)];

    protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
    {
        Assert.Equal(Secret, request.Headers.GetValues("X-NABD-Webhook-Secret").Single());
        var body = await request.Content!.ReadFromJsonAsync<JsonElement>(cancellationToken);
        if (request.RequestUri!.ToString() == "https://n8n.example.com/webhook/nabd/end-conversation")
        {
            SummaryRequests.Enqueue(body);
            return _summaries.TryGetValue(body.GetProperty("conversationId").GetGuid(), out var item)
                ? new HttpResponseMessage(HttpStatusCode.OK) { Content = JsonContent.Create(item) }
                : new HttpResponseMessage(HttpStatusCode.ServiceUnavailable);
        }

        Assert.Equal("https://n8n.example.com/webhook/nabd/chat", request.RequestUri!.ToString());
        Requests.Enqueue(body);
        return _answers.TryGetValue(body.GetProperty("conversationId").GetGuid(), out var answer) ? await answer(body) : Reply(body, "question", "Since when?");
    }
}
