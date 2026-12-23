using MediatR;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Nabd.Application.Conversations;
using Nabd.Domain.Appointments;
using Nabd.Domain.Common;
using Nabd.Domain.Conversations;
using Nabd.Domain.Engagement;
using Nabd.Domain.Payments;

namespace Nabd.Application.Live;

public enum LiveChannel { Queue, Notifications, Conversations, Chat }

/// <summary>
/// Tells open browsers that something changed. Messages carry ids, statuses and times only, and the browser then reads the data through the API,
/// where the access rules apply.
/// </summary>
public interface ILiveUpdates
{
    Task SendAsync(LiveChannel channel, IReadOnlyCollection<Guid> userIds, string message, object payload);
    Task SendToAdminsAsync(LiveChannel channel, Guid tenantId, string message, object payload);
}

public sealed record QueueUpdate(Guid DoctorId, Guid BranchId, DateOnly Day);
public sealed record AppointmentUpdate(Guid AppointmentId, AppointmentStatus Status);
public sealed record PaymentUpdate(Guid PaymentId, Guid AppointmentId, PaymentStatus Status);
public sealed record NotificationUpdate(Guid NotificationId);
public sealed record ConversationUpdate(Guid ConversationId, ConversationStatus Status);
public sealed record EmergencyUpdate(Guid ConversationId);
public sealed record MessageUpdate(Guid PatientId, Guid DoctorId, Guid MessageId, bool IsFromDoctor);
public sealed record MessagesDeliveredUpdate(string ConversationId, Guid PatientId, Guid DoctorId, Guid[] MessageIds, DateTime DeliveredAt);
public sealed record MessagesReadUpdate(string ConversationId, Guid PatientId, Guid DoctorId, Guid[] MessageIds, Guid ReadByUserId, DateTime ReadAt);

/// <summary>
/// Works out who may know about a change at the moment it happens, so nobody keeps receiving updates they lost the right to.
/// The change is already saved by then, so a failure here is logged and never reaches the caller.
/// </summary>
public sealed class LiveUpdateHandlers(INabdDb db, ITenantContext tenant, ILiveUpdates live, ILogger<LiveUpdateHandlers> logger) :
    INotificationHandler<DomainEventNotification<QueueChanged>>,
    INotificationHandler<DomainEventNotification<AppointmentConfirmed>>,
    INotificationHandler<DomainEventNotification<AppointmentReleased>>,
    INotificationHandler<DomainEventNotification<AppointmentRescheduled>>,
    INotificationHandler<DomainEventNotification<PaymentSucceeded>>,
    INotificationHandler<DomainEventNotification<PaymentFailed>>,
    INotificationHandler<DomainEventNotification<NotificationCreated>>,
    INotificationHandler<DomainEventNotification<ConversationStatusChanged>>,
    INotificationHandler<DomainEventNotification<ConversationEnded>>,
    INotificationHandler<DomainEventNotification<EmergencyRaised>>,
    INotificationHandler<DomainEventNotification<EmergencyAcknowledged>>
{
    public Task Handle(DomainEventNotification<QueueChanged> n, CancellationToken ct) => TryAsync(async () =>
    {
        var e = n.Event;
        var users = await (from t in db.QueueTickets
                           join p in db.Patients on t.PatientId equals p.Id
                           where t.DoctorId == e.DoctorId && t.Day == e.Day
                           select p.UserId).Union(db.Doctors.Where(d => d.Id == e.DoctorId).Select(d => d.UserId)).ToListAsync();
        var update = new QueueUpdate(e.DoctorId, e.BranchId, e.Day);
        await live.SendAsync(LiveChannel.Queue, users, "QueueUpdated", update);
        await live.SendToAdminsAsync(LiveChannel.Queue, tenant.TenantId!.Value, "QueueUpdated", update);
    });

    public Task Handle(DomainEventNotification<AppointmentConfirmed> n, CancellationToken ct) => AppointmentAsync(n.Event.AppointmentId);
    public Task Handle(DomainEventNotification<AppointmentReleased> n, CancellationToken ct) => AppointmentAsync(n.Event.AppointmentId);
    public Task Handle(DomainEventNotification<AppointmentRescheduled> n, CancellationToken ct) => AppointmentAsync(n.Event.AppointmentId);
    public Task Handle(DomainEventNotification<PaymentSucceeded> n, CancellationToken ct) => PaymentAsync(n.Event.PaymentId);
    public Task Handle(DomainEventNotification<PaymentFailed> n, CancellationToken ct) => PaymentAsync(n.Event.PaymentId);

    public Task Handle(DomainEventNotification<NotificationCreated> n, CancellationToken ct) => TryAsync(() =>
        live.SendAsync(LiveChannel.Notifications, [n.Event.UserId], "NotificationCreated", new NotificationUpdate(n.Event.NotificationId)));

    public Task Handle(DomainEventNotification<ConversationStatusChanged> n, CancellationToken ct) => TryAsync(async () =>
    {
        var patient = await db.Patients.Where(p => p.Id == n.Event.PatientId).Select(p => p.UserId).SingleAsync();
        await live.SendAsync(LiveChannel.Conversations, [patient], "ConversationStatusChanged", new ConversationUpdate(n.Event.ConversationId, n.Event.Status));
        // After a decision or a booking, the doctors' AI Review list shows the new status. A new item is announced by ReviewCreated.
        if (n.Event.Status > ConversationStatus.PendingDoctorReview)
            await live.SendAsync(LiveChannel.Conversations, await db.DoctorUsers(n.Event.SpecialtyId).ToListAsync(), "ReviewUpdated", new ConversationUpdate(n.Event.ConversationId, n.Event.Status));
    });

    /// <summary>A new AI Review item, for the doctors of its specialty only.</summary>
    public Task Handle(DomainEventNotification<ConversationEnded> n, CancellationToken ct) => TryAsync(async () =>
        await live.SendAsync(LiveChannel.Conversations, await db.DoctorUsers(n.Event.SpecialtyId).ToListAsync(), "ReviewCreated",
            new ConversationUpdate(n.Event.ConversationId, ConversationStatus.PendingDoctorReview)));

    public Task Handle(DomainEventNotification<EmergencyRaised> n, CancellationToken ct) => EmergencyAsync("EmergencyRaised", n.Event.ConversationId, n.Event.SpecialtyId);
    public Task Handle(DomainEventNotification<EmergencyAcknowledged> n, CancellationToken ct) => EmergencyAsync("EmergencyAcknowledged", n.Event.ConversationId, n.Event.SpecialtyId);

    private Task EmergencyAsync(string message, Guid conversationId, Guid specialtyId) => TryAsync(async () =>
    {
        var update = new EmergencyUpdate(conversationId);
        await live.SendAsync(LiveChannel.Conversations, await db.DoctorUsers(specialtyId).ToListAsync(), message, update);
        await live.SendToAdminsAsync(LiveChannel.Conversations, tenant.TenantId!.Value, message, update);
    });

    private Task AppointmentAsync(Guid id) => TryAsync(async () =>
    {
        var a = await (from x in db.Appointments
                       join p in db.Patients on x.PatientId equals p.Id
                       join d in db.Doctors on x.DoctorId equals d.Id
                       where x.Id == id
                       select new { x.Status, Patient = p.UserId, Doctor = d.UserId, x.ConfirmedAt }).SingleAsync();
        // A time that was only held and then given up never concerned the doctor.
        Guid[] users = a.ConfirmedAt is null ? [a.Patient] : [a.Patient, a.Doctor];
        var update = new AppointmentUpdate(id, a.Status);
        await live.SendAsync(LiveChannel.Notifications, users, "AppointmentUpdated", update);
        if (a.ConfirmedAt is not null) await live.SendToAdminsAsync(LiveChannel.Notifications, tenant.TenantId!.Value, "AppointmentUpdated", update);
    });

    private Task PaymentAsync(Guid id) => TryAsync(async () =>
    {
        var x = await (from pay in db.Payments
                       join p in db.Patients on pay.PatientId equals p.Id
                       where pay.Id == id
                       select new { pay.AppointmentId, pay.Status, p.UserId }).SingleAsync();
        await live.SendAsync(LiveChannel.Notifications, [x.UserId], "PaymentUpdated", new PaymentUpdate(id, x.AppointmentId, x.Status));
    });

    private async Task TryAsync(Func<Task> send)
    {
        try
        {
            await send();
        }
        catch (Exception e)
        {
            logger.LogError(e, "A live update could not be sent. The change itself is saved.");
        }
    }
}

public sealed record NotificationDto(Guid Id, NotificationKind Kind, string BodyEn, string BodyAr, Guid? ConversationId, Guid? AppointmentId, DateTime CreatedAt, bool IsRead);
public sealed record NotificationListDto(IReadOnlyCollection<NotificationDto> Items, int Unread);

/// <summary>The signed-in user's latest notifications.</summary>
public sealed record ListNotificationsQuery : IRequest<Result<NotificationListDto>>;

public sealed record ReadNotificationCommand(Guid Id) : IRequest<Result>;

public sealed class NotificationsHandler(INabdDb db, ICurrentUser user, TimeProvider clock)
    : IRequestHandler<ListNotificationsQuery, Result<NotificationListDto>>, IRequestHandler<ReadNotificationCommand, Result>
{
    private const int Latest = 50;

    public async Task<Result<NotificationListDto>> Handle(ListNotificationsQuery q, CancellationToken ct)
    {
        var mine = db.Notifications.AsNoTracking().Where(n => n.UserId == user.UserId);
        var items = await mine.OrderByDescending(n => n.CreatedAt).ThenByDescending(n => n.Id).Take(Latest)
            .Select(n => new NotificationDto(n.Id, n.Kind, n.Body.En, n.Body.Ar, n.ConversationId, n.AppointmentId, n.CreatedAt, n.ReadAt != null)).ToArrayAsync(ct);
        return new NotificationListDto(items, await mine.CountAsync(n => n.ReadAt == null, ct));
    }

    public async Task<Result> Handle(ReadNotificationCommand c, CancellationToken ct)
    {
        var notification = await db.Notifications.FirstOrDefaultAsync(n => n.Id == c.Id && n.UserId == user.UserId, ct);
        if (notification is null) return Error.NotFound("notification.not_found", "Notification not found.");
        notification.MarkRead(clock.GetUtcNow().UtcDateTime);
        await db.SaveChangesAsync(ct);
        return Result.Success();
    }
}
