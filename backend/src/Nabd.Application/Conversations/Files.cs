using MediatR;
using Microsoft.EntityFrameworkCore;
using Nabd.Application.Access;
using Nabd.Domain.Common;
using Nabd.Domain.Conversations;
using Nabd.Domain.Records;

namespace Nabd.Application.Conversations;

/// <summary>The stream must support seeking, as uploaded form files do.</summary>
public sealed record UploadAttachmentCommand(Guid ConversationId, string FileName, string ContentType, Stream Content) : IRequest<Result<AttachmentDto>>;

public sealed record FileContent(Stream Content, string ContentType, string FileName);
public sealed record OpenFileQuery(Guid Id) : IRequest<Result<FileContent>>;

public sealed class FilesHandler(INabdDb db, AccessRules access, ICurrentUser user, IFileStorage storage) :
    IRequestHandler<UploadAttachmentCommand, Result<AttachmentDto>>, IRequestHandler<OpenFileQuery, Result<FileContent>>
{
    public async Task<Result<AttachmentDto>> Handle(UploadAttachmentCommand c, CancellationToken ct)
    {
        var conversation = await (await access.ConversationsAsync(ct)).AsNoTracking().FirstOrDefaultAsync(x => x.Id == c.ConversationId, ct);
        if (conversation is null) return ConversationErrors.NotFound;
        if (conversation.Status != ConversationStatus.InProgress) return ConversationErrors.Ended;

        // Browsers add details such as "audio/webm;codecs=opus".
        var type = c.ContentType.Split(';')[0].Trim().ToLowerInvariant();
        var created = MedicalFile.Create(conversation.PatientId, user.UserId, conversation.SpecialtyId, MedicalFileKind.ChatAttachment, c.FileName, type, c.Content.Length, null);
        if (created.IsFailure) return created.Error;
        var start = new byte[FileSignature.Length];
        var read = await c.Content.ReadAtLeastAsync(start, start.Length, throwOnEndOfStream: false, ct);
        if (!FileSignature.Matches(type, start.AsSpan(0, read))) return Error.Validation("file.type", "This file is not what its type says.");

        var file = created.Value;
        c.Content.Position = 0;
        await storage.SaveAsync(file.StorageKey, c.Content, ct);
        try
        {
            db.MedicalFiles.Add(file);
            await db.SaveChangesAsync(ct);
        }
        catch
        {
            await storage.DeleteAsync(file.StorageKey);
            throw;
        }

        return new AttachmentDto(file.Id, file.FileName, file.ContentType, file.SizeBytes);
    }

    public async Task<Result<FileContent>> Handle(OpenFileQuery q, CancellationToken ct)
    {
        var file = await (await access.MedicalFilesAsync(ct)).AsNoTracking().FirstOrDefaultAsync(f => f.Id == q.Id, ct);
        if (file is null || await storage.OpenAsync(file.StorageKey, ct) is not { } stream) return Error.NotFound("file.not_found", "File not found.");
        return new FileContent(stream, file.ContentType, file.FileName);
    }
}
