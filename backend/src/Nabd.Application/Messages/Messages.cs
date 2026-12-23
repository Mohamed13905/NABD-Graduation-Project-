using MediatR;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Nabd.Application.Access;
using Nabd.Application.Conversations;
using Nabd.Application.Live;
using Nabd.Domain.Appointments;
using Nabd.Domain.Common;
using Nabd.Domain.Engagement;
using Nabd.Domain.Records;

namespace Nabd.Application.Messages;

/// <summary>The start of the latest message, for the preview in the list.</summary>
public sealed record MessagePreviewDto(string Text, bool IsFromDoctor, AttachmentDto? Attachment);

public sealed record MessageThreadDto(
    Guid PatientId, Guid DoctorId, string PatientNameEn, string PatientNameAr, string DoctorNameEn, string DoctorNameAr, DateTime? LastMessageAt, int Unread,
    MessagePreviewDto? LastMessage);

public sealed record DirectMessageDto(
    Guid Id, Guid PatientId, Guid DoctorId, bool IsFromDoctor, string Text, AttachmentDto? Attachment, DateTime SentAt, DateTime? ReadAt);

internal static class MessageRules
{
    public static readonly Error NotAllowed = Error.NotFound("message.thread_not_found", "You cannot message this person.");
    public static readonly Error OtherRequired = Error.Validation("message.recipient", "Choose who to message.");

    public static readonly LocalizedText ToPatient = LocalizedText.Create(
        "You have a new message from your doctor. Open Doctor Chat to read it.", "لديك رسالة جديدة من طبيبك. افتح محادثة الطبيب لقراءتها.").Value;

    public static readonly LocalizedText ToDoctor = LocalizedText.Create(
        "You have a new message from a patient. Open Messages to read it.", "لديك رسالة جديدة من مريض. افتح الرسائل لقراءتها.").Value;

    /// <summary>A visit that went ahead or is confirmed. A hold or a cancelled booking does not count.</summary>
    public static IQueryable<Appointment> Booked(INabdDb db) => db.Appointments.Where(a =>
        a.Status == AppointmentStatus.Confirmed || a.Status == AppointmentStatus.Completed || a.Status == AppointmentStatus.NoShow);
}

/// <summary>The signed-in user's side of a conversation with one patient or one doctor.</summary>
internal sealed class Parties(INabdDb db, AccessRules access)
{
    /// <summary>The pair, with the signed-in user on one side. Patients name a doctor; doctors name a patient.</summary>
    public async Task<Result<(Guid PatientId, Guid DoctorId, bool IsDoctor)>> PairAsync(Guid? patientId, Guid? doctorId, CancellationToken ct)
    {
        if (await access.OwnPatientIdAsync(ct) is { } me)
            return doctorId is { } d ? (me, d, false) : MessageRules.OtherRequired;
        if (await access.OwnDoctorIdAsync(ct) is { } doctor)
            return patientId is { } p ? (p, doctor, true) : MessageRules.OtherRequired;
        return MessageRules.NotAllowed;
    }

    /// <summary>
    /// Patients may write to doctors they have a visit with. Doctors may write to patients they may open.
    /// Either may answer once the other has written.
    /// </summary>
    public async Task<bool> MayWriteAsync(Guid patientId, Guid doctorId, bool isDoctor, CancellationToken ct)
    {
        if (await db.DirectMessages.AnyAsync(m => m.PatientId == patientId && m.DoctorId == doctorId, ct)) return true;
        if (isDoctor) return await (await access.PatientsAsync(ct)).AnyAsync(p => p.Id == patientId, ct);
        return await db.Doctors.AnyAsync(d => d.Id == doctorId && d.IsActive, ct)
            && await MessageRules.Booked(db).AnyAsync(a => a.PatientId == patientId && a.DoctorId == doctorId, ct);
    }
}

/// <summary>Everyone the signed-in user has written with or may write to, latest conversation first.</summary>
public sealed record ListThreadsQuery : IRequest<Result<MessageThreadDto[]>>;

/// <summary>The latest 200 messages with one person, oldest first. Opening them marks the other side's messages read.</summary>
public sealed record GetThreadQuery(Guid? PatientId, Guid? DoctorId) : IRequest<Result<DirectMessageDto[]>>;

/// <summary>Patients give doctorId; doctors give patientId. A message needs text, a file uploaded for it, or both.</summary>
public sealed record SendDirectMessageCommand(Guid? PatientId, Guid? DoctorId, string? Text, Guid? AttachmentId) : IRequest<Result<DirectMessageDto>>;

/// <summary>A file for a message that is sent next. Doctors give the patient it is for.</summary>
public sealed record UploadMessageFileCommand(Guid? PatientId, Guid? DoctorId, string FileName, string ContentType, Stream Content) : IRequest<Result<AttachmentDto>>;

public sealed class MessagesHandler(
    INabdDb db, AccessRules access, ICurrentUser user, IFileStorage storage, ILiveUpdates live, TimeProvider clock, ILogger<MessagesHandler> logger) :
    IRequestHandler<ListThreadsQuery, Result<MessageThreadDto[]>>,
    IRequestHandler<GetThreadQuery, Result<DirectMessageDto[]>>,
    IRequestHandler<SendDirectMessageCommand, Result<DirectMessageDto>>,
    IRequestHandler<UploadMessageFileCommand, Result<AttachmentDto>>
{
    /// <summary>SQL's SUBSTRING accepts a length past the end of the text.</summary>
    private const int PreviewLength = 120;

    private readonly Parties parties = new(db, access);

    public async Task<Result<MessageThreadDto[]>> Handle(ListThreadsQuery q, CancellationToken ct)
    {
        if (await access.OwnPatientIdAsync(ct) is { } me)
        {
            var doctors = MessageRules.Booked(db).Where(a => a.PatientId == me).Select(a => a.DoctorId)
                .Union(db.DirectMessages.Where(m => m.PatientId == me).Select(m => m.DoctorId));
            return await Threads(db.Patients.Where(p => p.Id == me), db.Doctors.Where(d => doctors.Contains(d.Id)), false).ToArrayAsync(ct);
        }
        if (await access.OwnDoctorIdAsync(ct) is { } doctor)
        {
            var patients = MessageRules.Booked(db).Where(a => a.DoctorId == doctor).Select(a => a.PatientId)
                .Union(db.DirectMessages.Where(m => m.DoctorId == doctor).Select(m => m.PatientId));
            return await Threads(db.Patients.Where(p => patients.Contains(p.Id)), db.Doctors.Where(d => d.Id == doctor), true).ToArrayAsync(ct);
        }
        return MessageRules.NotAllowed;
    }

    private IQueryable<MessageThreadDto> Threads(IQueryable<Domain.Patients.Patient> patients, IQueryable<Domain.Doctors.Doctor> doctors, bool isDoctor) =>
        from p in patients
        from d in doctors
        from last in db.DirectMessages.Where(m => m.PatientId == p.Id && m.DoctorId == d.Id).OrderByDescending(m => m.SentAt).ThenByDescending(m => m.Id).Take(1).DefaultIfEmpty()
        from f in db.MedicalFiles.Where(f => f.Id == last.MedicalFileId).DefaultIfEmpty()
        orderby last == null, last.SentAt descending
        select new MessageThreadDto(p.Id, d.Id, p.Name.En, p.Name.Ar, d.Name.En, d.Name.Ar, last == null ? null : last.SentAt,
            db.DirectMessages.Count(m => m.PatientId == p.Id && m.DoctorId == d.Id && m.ReadAt == null && m.IsFromDoctor != isDoctor),
            last == null ? null : new MessagePreviewDto(last.Content.Substring(0, PreviewLength), last.IsFromDoctor,
                f == null ? null : new AttachmentDto(f.Id, f.FileName, f.ContentType, f.SizeBytes)));

    public async Task<Result<DirectMessageDto[]>> Handle(GetThreadQuery q, CancellationToken ct)
    {
        var pair = await parties.PairAsync(q.PatientId, q.DoctorId, ct);
        if (pair.IsFailure) return pair.Error;
        var (patientId, doctorId, isDoctor) = pair.Value;

        var unread = await db.DirectMessages.Where(m => m.PatientId == patientId && m.DoctorId == doctorId && m.IsFromDoctor != isDoctor && m.ReadAt == null).ToListAsync(ct);
        if (unread.Count > 0)
        {
            var now = clock.GetUtcNow().UtcDateTime;
            unread.ForEach(m => m.MarkRead(now));
            await db.SaveChangesAsync(ct);
        }

        var latest = Project(db.DirectMessages.Where(m => m.PatientId == patientId && m.DoctorId == doctorId).OrderByDescending(m => m.SentAt).Take(200));
        return (await latest.ToArrayAsync(ct)).OrderBy(m => m.SentAt).ToArray();
    }

    public async Task<Result<DirectMessageDto>> Handle(SendDirectMessageCommand c, CancellationToken ct)
    {
        var pair = await parties.PairAsync(c.PatientId, c.DoctorId, ct);
        if (pair.IsFailure) return pair.Error;
        var (patientId, doctorId, isDoctor) = pair.Value;
        if (!await parties.MayWriteAsync(patientId, doctorId, isDoctor, ct)) return MessageRules.NotAllowed;

        // Only a file this user uploaded for this patient, and not sent before.
        if (c.AttachmentId is { } fileId && !await db.MedicalFiles.AnyAsync(f =>
                f.Id == fileId && f.UploadedByUserId == user.UserId && f.PatientId == patientId && f.Kind == MedicalFileKind.ChatAttachment
                && !db.DirectMessages.Any(m => m.MedicalFileId == fileId), ct))
            return ConversationErrors.AttachmentNotFound;

        var sent = DirectMessage.Send(patientId, doctorId, isDoctor, c.Text, clock.GetUtcNow().UtcDateTime, c.AttachmentId);
        if (sent.IsFailure) return sent.Error;

        // One notification until the other side reads, not one per message.
        var waiting = await db.DirectMessages.AnyAsync(m => m.PatientId == patientId && m.DoctorId == doctorId && m.IsFromDoctor == isDoctor && m.ReadAt == null, ct);
        var users = await (from p in db.Patients.Where(p => p.Id == patientId)
                           from d in db.Doctors.Where(d => d.Id == doctorId)
                           select new { Patient = p.UserId, Doctor = d.UserId }).SingleAsync(ct);
        db.DirectMessages.Add(sent.Value);
        if (!waiting)
            db.Notifications.Add(isDoctor
                ? Notification.Create(users.Patient, NotificationKind.DirectMessage, MessageRules.ToPatient)
                : Notification.Create(users.Doctor, NotificationKind.DirectMessage, MessageRules.ToDoctor));
        await db.SaveChangesAsync(ct);

        // The message is saved, so a failed live update is only logged. Each browser reads the thread again through the API.
        try
        {
            await live.SendAsync(LiveChannel.Chat, [users.Patient, users.Doctor], "MessageCreated", new MessageUpdate(patientId, doctorId, sent.Value.Id));
        }
        catch (Exception e)
        {
            logger.LogWarning(e, "Sending the live update for message {MessageId} failed.", sent.Value.Id);
        }
        return await Project(db.DirectMessages.Where(m => m.Id == sent.Value.Id)).SingleAsync(ct);
    }

    public async Task<Result<AttachmentDto>> Handle(UploadMessageFileCommand c, CancellationToken ct)
    {
        var pair = await parties.PairAsync(c.PatientId, c.DoctorId, ct);
        if (pair.IsFailure) return pair.Error;
        var (patientId, doctorId, isDoctor) = pair.Value;
        if (!await parties.MayWriteAsync(patientId, doctorId, isDoctor, ct)) return MessageRules.NotAllowed;

        // Browsers add details such as "audio/webm;codecs=opus".
        var type = c.ContentType.Split(';')[0].Trim().ToLowerInvariant();
        var created = MedicalFile.Create(patientId, user.UserId, null, MedicalFileKind.ChatAttachment, c.FileName, type, c.Content.Length, null);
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

    private IQueryable<DirectMessageDto> Project(IQueryable<DirectMessage> messages) =>
        from m in messages
        from f in db.MedicalFiles.Where(f => f.Id == m.MedicalFileId).DefaultIfEmpty()
        select new DirectMessageDto(m.Id, m.PatientId, m.DoctorId, m.IsFromDoctor, m.Content,
            f == null ? null : new AttachmentDto(f.Id, f.FileName, f.ContentType, f.SizeBytes), m.SentAt, m.ReadAt);
}
