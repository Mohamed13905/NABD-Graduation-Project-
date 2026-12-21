using System.Security.Cryptography;
using System.Text;
using MediatR;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Options;
using Nabd.Application;
using Nabd.Application.Conversations;
using Nabd.Domain.Conversations;
using Nabd.Domain.Records;
using Nabd.Infrastructure.Ai;
using Nabd.Infrastructure.Persistence;

namespace Nabd.WebApi;

public sealed record MessageRequest(Guid ClientMessageId, string? Text, Guid? AttachmentId);
public sealed record ConfirmReviewRequest(string RowVersion);
public sealed record EditReviewRequest(string RowVersion, string Response);
public sealed record RequestAppointmentRequest(string RowVersion, string Reason);

internal static class ConversationEndpoints
{
    public const string RateLimit = "chat";

    /// <summary>Room for the form around the file itself.</summary>
    private const long MaxUploadBytes = MedicalFile.MaxBytes + 64 * 1024;
    private const long MaxSummaryBytes = 1024 * 1024;

    public static void MapConversations(this IEndpointRouteBuilder api)
    {
        var chat = api.MapGroup("/conversations").WithTags("AI chat").RequireAuthorization(Policies.Patient);
        chat.MapPost("", async (StartConversationCommand c, ISender s, CancellationToken ct) => (await s.Send(c, ct)).ToHttp()).RequireRateLimiting(RateLimit).Produces<ConversationDto>();
        chat.MapGet("", async (ISender s, CancellationToken ct) => (await s.Send(new ListConversationsQuery(), ct)).ToHttp()).Produces<ConversationSummaryDto[]>();
        chat.MapGet("/{id:guid}", async (Guid id, ISender s, CancellationToken ct) => (await s.Send(new GetConversationQuery(id), ct)).ToHttp()).Produces<ConversationDto>();
        chat.MapPost("/{id:guid}/messages", async (Guid id, MessageRequest r, ISender s, CancellationToken ct) =>
            (await s.Send(new SendMessageCommand(id, r.ClientMessageId, r.Text, r.AttachmentId), ct)).ToHttp()).RequireRateLimiting(RateLimit).Produces<SentMessageDto>();
        chat.MapPost("/{id:guid}/end", async (Guid id, ISender s, CancellationToken ct) => (await s.Send(new EndConversationCommand(id), ct)).ToHttp()).Produces<ConversationDto>();
        // Calls need a bearer token, which other sites cannot send, so no antiforgery token is needed.
        chat.MapPost("/{id:guid}/attachments", async (Guid id, IFormFile file, ISender s, CancellationToken ct) =>
        {
            await using var content = file.OpenReadStream();
            return (await s.Send(new UploadAttachmentCommand(id, file.FileName, file.ContentType, content), ct)).ToHttp();
        }).DisableAntiforgery().WithMetadata(new RequestSizeLimitAttribute(MaxUploadBytes)).RequireRateLimiting(RateLimit).Produces<AttachmentDto>();

        api.MapGet("/files/{id:guid}", async (Guid id, HttpContext http, ISender s, CancellationToken ct) =>
        {
            var file = await s.Send(new OpenFileQuery(id), ct);
            if (file.IsFailure) return file.Error.ToProblem();
            // Always a download with its stored type, so an uploaded file can never run as a page.
            http.Response.Headers.XContentTypeOptions = "nosniff";
            http.Response.Headers.CacheControl = "private, no-store";
            return Results.File(file.Value.Content, file.Value.ContentType, file.Value.FileName);
        }).WithTags("Files").RequireAuthorization();

        // Doctors only. Each sees the items of their own specialties, and gets 404 for any other.
        var reviews = api.MapGroup("/reviews").WithTags("AI review").RequireAuthorization(Policies.Doctor);
        reviews.MapGet("", async (ConversationStatus? status, ISender s, CancellationToken ct) => (await s.Send(new ListReviewsQuery(status), ct)).ToHttp()).Produces<ReviewDto[]>();
        reviews.MapGet("/{conversationId:guid}", async (Guid conversationId, ISender s, CancellationToken ct) => (await s.Send(new GetReviewQuery(conversationId), ct)).ToHttp()).Produces<ReviewDto>();
        reviews.MapPost("/{conversationId:guid}/confirm", async (Guid conversationId, ConfirmReviewRequest r, ISender s, CancellationToken ct) =>
            (await s.Send(new ConfirmReviewCommand(conversationId, r.RowVersion), ct)).ToHttp()).Produces<ReviewDto>();
        reviews.MapPost("/{conversationId:guid}/edit", async (Guid conversationId, EditReviewRequest r, ISender s, CancellationToken ct) =>
            (await s.Send(new EditReviewCommand(conversationId, r.RowVersion, r.Response), ct)).ToHttp()).Produces<ReviewDto>();
        reviews.MapPost("/{conversationId:guid}/request-appointment", async (Guid conversationId, RequestAppointmentRequest r, ISender s, CancellationToken ct) =>
            (await s.Send(new RequestAppointmentCommand(conversationId, r.RowVersion, r.Reason), ct)).ToHttp()).Produces<ReviewDto>();

        api.MapPost("/webhooks/n8n/case-summary", ReceiveSummaryAsync).AllowAnonymous().WithTags("Webhooks")
            .WithMetadata(new FindsItsOwnClinic(), new RequestSizeLimitAttribute(MaxSummaryBytes))
            .WithSummary("Called by n8n only, with X-NABD-Webhook-Secret and Idempotency-Key.");

        var emergencies = api.MapGroup("/emergencies").WithTags("Emergencies").RequireAuthorization(Policies.Staff);
        emergencies.MapGet("", async (ISender s, CancellationToken ct) => (await s.Send(new ListEmergenciesQuery(), ct)).ToHttp()).Produces<EmergencyDto[]>();
        emergencies.MapPost("/{conversationId:guid}/acknowledge", async (Guid conversationId, ISender s, CancellationToken ct) =>
            (await s.Send(new AcknowledgeEmergencyCommand(conversationId), ct)).ToHttp());
    }

    /// <summary>A review item n8n posts after answering 202. Answers 204 once applied, so n8n stops retrying.</summary>
    private static async Task<IResult> ReceiveSummaryAsync(
        HttpRequest request, N8nAssistant.CaseSummary? body, IOptions<N8nSettings> options, ConversationClinics clinics, TenantRunner runner, CancellationToken ct)
    {
        var secret = options.Value.WebhookSecret;
        var sent = request.Headers[N8nAssistant.SecretHeader].ToString();
        if (secret.Length == 0 || !CryptographicOperations.FixedTimeEquals(Encoding.UTF8.GetBytes(secret), Encoding.UTF8.GetBytes(sent)))
            return Results.Problem(statusCode: 403, detail: "Wrong webhook secret.", extensions: new Dictionary<string, object?> { ["code"] = "webhook.secret" });
        var key = request.Headers["Idempotency-Key"].ToString();
        if (key.Length == 0 || body is null)
            return Results.Problem(statusCode: 400, detail: "An Idempotency-Key header and a review item are required.", extensions: new Dictionary<string, object?> { ["code"] = "request.invalid" });
        // Without a summary there is nothing to apply. The doctor still has the transcript.
        if (N8nAssistant.ToReply(body) is not { } reply) return Results.NoContent();
        if (await clinics.FindAsync(body.ConversationId, ct) is not { } clinic) return Results.NotFound();
        var applied = await runner.RunAsync(clinic, s => s.GetRequiredService<ISender>().Send(new ApplyAiSummaryCommand(key, body.ConversationId, body.SpecialtyId, reply), ct));
        return applied.IsSuccess ? Results.NoContent() : applied.Error.ToProblem();
    }
}
