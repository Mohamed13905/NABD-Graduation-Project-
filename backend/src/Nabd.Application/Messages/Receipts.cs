using MediatR;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Nabd.Application.Access;
using Nabd.Application.Live;
using Nabd.Domain.Common;
using Nabd.Domain.Engagement;

namespace Nabd.Application.Messages;

/// <summary>How far a message got. Worked out from its times, so the two can never disagree.</summary>
public enum MessageStatus { Sent, Delivered, Read }

/// <summary>The recipient's browser has these messages. Without ids, it means every message waiting for the signed-in user.</summary>
public sealed record MarkMessagesDeliveredCommand(Guid[]? MessageIds) : IRequest<Result>;

/// <summary>The recipient has seen a conversation up to and including this message.</summary>
public sealed record MarkMessagesReadCommand(Guid LastReadMessageId) : IRequest<Result>;

/// <summary>
/// Only the recipient can move a message forward: every query is limited to messages the other side wrote to the signed-in user.
/// Repeating a call changes nothing and tells nobody.
/// </summary>
public sealed class MessageReceiptsHandler(
    INabdDb db, AccessRules access, ICurrentUser user, ILiveUpdates live, TimeProvider clock, ILogger<MessageReceiptsHandler> logger) :
    IRequestHandler<MarkMessagesDeliveredCommand, Result>, IRequestHandler<MarkMessagesReadCommand, Result>
{
    private const int MaxIds = 200;

    private static readonly Error TooMany = Error.Validation("message.too_many", $"Send at most {MaxIds} messages at a time.");
    private static readonly Error NotFound = Error.NotFound("message.not_found", "Message not found.");

    public async Task<Result> Handle(MarkMessagesDeliveredCommand c, CancellationToken ct)
    {
        if (c.MessageIds?.Length > MaxIds) return TooMany;
        if (await ReceivedAsync(ct) is not { } received) return MessageRules.NotAllowed;

        var waiting = received.Where(m => m.DeliveredAt == null && m.ReadAt == null);
        if (c.MessageIds is { } ids) waiting = waiting.Where(m => ids.Contains(m.Id));
        var messages = await waiting.ToListAsync(ct);
        if (messages.Count == 0) return Result.Success();

        var now = clock.GetUtcNow().UtcDateTime;
        messages.ForEach(m => m.MarkDelivered(now));
        await db.SaveChangesAsync(ct);

        foreach (var thread in messages.GroupBy(m => (m.PatientId, m.DoctorId)))
        {
            var (patientId, doctorId) = thread.Key;
            await TellAsync(patientId, doctorId, "MessageDelivered",
                new MessagesDeliveredUpdate(ConversationId(patientId, doctorId), patientId, doctorId, thread.Select(m => m.Id).ToArray(), now));
        }
        return Result.Success();
    }

    public async Task<Result> Handle(MarkMessagesReadCommand c, CancellationToken ct)
    {
        if (await ReceivedAsync(ct) is not { } received) return NotFound;
        var last = await received.Where(m => m.Id == c.LastReadMessageId).Select(m => new { m.PatientId, m.DoctorId, m.SentAt }).FirstOrDefaultAsync(ct);
        if (last is null) return NotFound;

        var messages = await received.Where(m => m.PatientId == last.PatientId && m.DoctorId == last.DoctorId && m.SentAt <= last.SentAt && m.ReadAt == null).ToListAsync(ct);
        if (messages.Count == 0) return Result.Success();

        var now = clock.GetUtcNow().UtcDateTime;
        messages.ForEach(m => m.MarkRead(now));
        await db.SaveChangesAsync(ct);
        await TellAsync(last.PatientId, last.DoctorId, "MessagesRead",
            new MessagesReadUpdate(ConversationId(last.PatientId, last.DoctorId), last.PatientId, last.DoctorId, messages.Select(m => m.Id).ToArray(), user.UserId, now));
        return Result.Success();
    }

    /// <summary>Messages written to the signed-in user, or null for someone who is neither a patient nor a doctor.</summary>
    private async Task<IQueryable<DirectMessage>?> ReceivedAsync(CancellationToken ct)
    {
        if (await access.OwnPatientIdAsync(ct) is { } patient) return db.DirectMessages.Where(m => m.PatientId == patient && m.IsFromDoctor);
        if (await access.OwnDoctorIdAsync(ct) is { } doctor) return db.DirectMessages.Where(m => m.DoctorId == doctor && !m.IsFromDoctor);
        return null;
    }

    /// <summary>A conversation is one patient and one doctor, so the pair is its id.</summary>
    private static string ConversationId(Guid patientId, Guid doctorId) => $"{patientId}|{doctorId}";

    /// <summary>Tells the sender, and the recipient's other tabs. The change is saved, so a failure here is only logged.</summary>
    private async Task TellAsync(Guid patientId, Guid doctorId, string message, object update)
    {
        try
        {
            var users = await (from p in db.Patients.Where(p => p.Id == patientId)
                               from d in db.Doctors.Where(d => d.Id == doctorId)
                               select new { Patient = p.UserId, Doctor = d.UserId }).SingleAsync();
            await live.SendAsync(LiveChannel.Chat, [users.Patient, users.Doctor], message, update);
        }
        catch (Exception e)
        {
            logger.LogWarning(e, "Sending the live update {Update} failed.", message);
        }
    }
}
