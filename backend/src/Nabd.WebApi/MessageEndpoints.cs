using MediatR;
using Microsoft.AspNetCore.Mvc;
using Nabd.Application.Articles;
using Nabd.Application.Conversations;
using Nabd.Application.Messages;
using Nabd.Domain.Engagement;
using Nabd.Domain.Records;

namespace Nabd.WebApi;

public sealed record SaveArticleRequest(string? SpecialtyKey, string? TitleEn, string? TitleAr, string? BodyEn, string? BodyAr, string? Cover);

internal static class MessageEndpoints
{
    /// <summary>Room for the form around the file itself.</summary>
    private const long MaxUploadBytes = MedicalFile.MaxBytes + 64 * 1024;

    /// <summary>An article with a 1 MB cover written as base64.</summary>
    private const long MaxArticleBytes = Article.MaxCoverBytes * 2 + Article.MaxBodyLength * 8;

    public static void MapMessages(this IEndpointRouteBuilder api)
    {
        // Patients name a doctor and doctors a patient. Live updates come from /hubs/chat.
        var messages = api.MapGroup("/messages").WithTags("Messages").RequireAuthorization(Policies.Care);
        messages.MapGet("/threads", async (ISender s, CancellationToken ct) => (await s.Send(new ListThreadsQuery(), ct)).ToHttp()).Produces<MessageThreadDto[]>();
        messages.MapGet("", async (Guid? patientId, Guid? doctorId, ISender s, CancellationToken ct) =>
            (await s.Send(new GetThreadQuery(patientId, doctorId), ct)).ToHttp()).Produces<DirectMessageDto[]>();
        messages.MapPost("", async (SendDirectMessageCommand c, ISender s, CancellationToken ct) => (await s.Send(c, ct)).ToHttp())
            .RequireRateLimiting(ConversationEndpoints.RateLimit).Produces<DirectMessageDto>();

        // Calls need a bearer token, which other sites cannot send, so no antiforgery token is needed.
        messages.MapPost("/attachments", async (IFormFile file, [FromForm] Guid? patientId, [FromForm] Guid? doctorId, ISender s, CancellationToken ct) =>
        {
            await using var content = file.OpenReadStream();
            return (await s.Send(new UploadMessageFileCommand(patientId, doctorId, file.FileName, file.ContentType, content), ct)).ToHttp();
        }).DisableAntiforgery().WithMetadata(new RequestSizeLimitAttribute(MaxUploadBytes)).RequireRateLimiting(ConversationEndpoints.RateLimit).Produces<AttachmentDto>();

        // No chat rate limit: a busy conversation sends one of these for every message that arrives.
        var receipts = api.MapGroup("/chat/messages").WithTags("Messages").RequireAuthorization(Policies.Care);
        receipts.MapPost("/delivered", async (MarkMessagesDeliveredCommand c, ISender s, CancellationToken ct) => (await s.Send(c, ct)).ToHttp());
        receipts.MapPost("/read", async (MarkMessagesReadCommand c, ISender s, CancellationToken ct) => (await s.Send(c, ct)).ToHttp());

        var articles = api.MapGroup("/articles").WithTags("Articles");
        articles.MapGet("", async (string? specialtyKey, ISender s, CancellationToken ct) => (await s.Send(new ListArticlesQuery(specialtyKey), ct)).ToHttp())
            .AllowAnonymous().Produces<ArticleDto[]>();
        articles.MapGet("/{id:guid}/cover/{key}", async (Guid id, string key, HttpContext http, ISender s, CancellationToken ct) =>
        {
            var file = await s.Send(new GetArticleCoverQuery(id, key), ct);
            if (file.IsFailure) return file.Error.ToProblem();
            http.Response.Headers.XContentTypeOptions = "nosniff";
            http.Response.Headers.CacheControl = "public, max-age=31536000, immutable";
            return Results.File(file.Value.Content, file.Value.ContentType);
        }).AllowAnonymous().WithMetadata(new FindsItsOwnClinic());

        var writing = articles.MapGroup("").RequireAuthorization(Policies.Doctor).WithMetadata(new RequestSizeLimitAttribute(MaxArticleBytes));
        writing.MapPost("", async (SaveArticleRequest r, ISender s, CancellationToken ct) =>
            (await s.Send(new SaveArticleCommand(null, r.SpecialtyKey, r.TitleEn, r.TitleAr, r.BodyEn, r.BodyAr, r.Cover), ct)).ToHttp()).Produces<ArticleDto>();
        writing.MapPut("/{id:guid}", async (Guid id, SaveArticleRequest r, ISender s, CancellationToken ct) =>
            (await s.Send(new SaveArticleCommand(id, r.SpecialtyKey, r.TitleEn, r.TitleAr, r.BodyEn, r.BodyAr, r.Cover), ct)).ToHttp()).Produces<ArticleDto>();
        writing.MapDelete("/{id:guid}", async (Guid id, ISender s, CancellationToken ct) => (await s.Send(new DeleteArticleCommand(id), ct)).ToHttp());
    }
}
