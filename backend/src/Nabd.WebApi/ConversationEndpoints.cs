using MediatR;
using Microsoft.AspNetCore.Mvc;
using Nabd.Application.Conversations;
using Nabd.Domain.Records;

namespace Nabd.WebApi;

public sealed record MessageRequest(Guid ClientMessageId, string? Text, Guid? AttachmentId);

internal static class ConversationEndpoints
{
    public const string RateLimit = "chat";

    /// <summary>Room for the form around the file itself.</summary>
    private const long MaxUploadBytes = MedicalFile.MaxBytes + 64 * 1024;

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

        var emergencies = api.MapGroup("/emergencies").WithTags("Emergencies").RequireAuthorization(Policies.Staff);
        emergencies.MapGet("", async (ISender s, CancellationToken ct) => (await s.Send(new ListEmergenciesQuery(), ct)).ToHttp()).Produces<EmergencyDto[]>();
        emergencies.MapPost("/{conversationId:guid}/acknowledge", async (Guid conversationId, ISender s, CancellationToken ct) =>
            (await s.Send(new AcknowledgeEmergencyCommand(conversationId), ct)).ToHttp());
    }
}
