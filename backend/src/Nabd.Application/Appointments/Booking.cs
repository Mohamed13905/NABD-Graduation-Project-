using System.Globalization;
using FluentValidation;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Nabd.Application.Access;
using Nabd.Application.Clinics;
using Nabd.Domain.Appointments;
using Nabd.Domain.Common;
using Nabd.Domain.Conversations;
using Nabd.Domain.Engagement;
using Nabd.Domain.Identity;
using Nabd.Domain.Payments;

namespace Nabd.Application.Appointments;

public sealed record AppointmentDto(
    Guid Id, Guid PatientId, string PatientNameEn, string PatientNameAr, Guid DoctorId, string DoctorNameEn, string DoctorNameAr, string SpecialtyKey,
    Guid BranchId, string BranchNameEn, string BranchNameAr, DateTime StartsAt, DateTime EndsAt, AppointmentStatus Status, decimal Fee, string Currency,
    DateTime? HoldExpiresAt, Guid? ConversationId);

internal static class AppointmentErrors
{
    public static readonly Error NotFound = Error.NotFound("appointment.not_found", "Appointment not found.");
    public static readonly Error PatientBusy = Error.Conflict("appointment.patient_busy", "You already have an appointment at this time.");
    public static readonly Error InQueue = Error.Conflict("appointment.in_queue", "The patient is already in the queue.");
    public static readonly Error NotBookable = Error.Conflict("specialty.not_bookable", "This specialty does not take bookings now.");
    public static readonly Error ConversationNotFound = Error.NotFound("conversation.not_found", "Conversation not found.");
}

internal static class AppointmentQueries
{
    public static IQueryable<AppointmentDto> ToDtos(this IQueryable<Appointment> appointments, INabdDb db) =>
        from a in appointments.AsNoTracking()
        join p in db.Patients on a.PatientId equals p.Id
        join d in db.Doctors on a.DoctorId equals d.Id
        join s in db.Specialties on a.SpecialtyId equals s.Id
        join b in db.Branches on a.BranchId equals b.Id
        orderby a.StartsAt, a.Id
        select new AppointmentDto(
            a.Id, p.Id, p.Name.En, p.Name.Ar, d.Id, d.Name.En, d.Name.Ar, s.Key, b.Id, b.Name.En, b.Name.Ar,
            a.StartsAt, a.EndsAt, a.Status, a.Fee.Amount, a.Fee.Currency, a.HoldExpiresAt, a.ConversationId);

    public static Task<AppointmentDto> ReadAsync(this INabdDb db, Guid id, CancellationToken ct) =>
        db.Appointments.Where(a => a.Id == id).ToDtos(db).SingleAsync(ct);
}

public enum Notice { Booked, Cancelled, CancelledWithRefund, Moved, PaidTooLate, Refunded }

/// <summary>What has to change together with an appointment: its conversation, its payment and the messages about it. The caller saves.</summary>
public sealed class BookingChanges(INabdDb db, Availability availability, TimeProvider clock)
{
    private DateTime Now => clock.GetUtcNow().UtcDateTime;

    /// <summary>Keeps the conversation that asked for this visit in step with it.</summary>
    public async Task SyncConversationAsync(Appointment appointment, CancellationToken ct)
    {
        if (appointment.ConversationId is not { } id) return;
        var conversation = await db.Conversations.SingleAsync(c => c.Id == id, ct);
        // The patient may already have a newer booking for the same conversation.
        if (conversation.AppointmentId == appointment.Id) conversation.SyncAppointment(appointment);
    }

    /// <summary>Gives a held time back, either because it ran out or because the patient chose another one.</summary>
    public async Task ReleaseHoldAsync(Appointment held, CancellationToken ct)
    {
        var released = held.IsHeldAt(Now) ? held.Cancel("Replaced by another time.", Now) : held.Expire(Now);
        if (released.IsSuccess) await SyncConversationAsync(held, ct);
    }

    /// <summary>Holds that ran out but are still stored would block the unique index, so they go first.</summary>
    public async Task ReleaseExpiredHoldsAsync(Guid doctorId, DateTime startsAt, CancellationToken ct)
    {
        var now = Now;
        foreach (var held in await db.Appointments.Where(a => a.DoctorId == doctorId && a.StartsAt == startsAt && a.Status == AppointmentStatus.Held && a.HoldExpiresAt <= now).ToListAsync(ct))
            await ReleaseHoldAsync(held, ct);
    }

    public Task<bool> IsPatientBusyAsync(Guid patientId, SlotDto slot, Guid? except, CancellationToken ct) => db.Appointments.AnyAsync(
        a => a.PatientId == patientId && a.Id != except && a.Status == AppointmentStatus.Confirmed && a.StartsAt < slot.EndsAt && a.EndsAt > slot.StartsAt, ct);

    public async Task ConfirmedAsync(Appointment appointment, CancellationToken ct)
    {
        await SyncConversationAsync(appointment, ct);
        await NotifyAsync(appointment, Notice.Booked, true, true, ct);
    }

    public async Task NotifyAsync(Appointment appointment, Notice notice, bool patient, bool doctor, CancellationToken ct)
    {
        var when = (await availability.ToLocalAsync(appointment.StartsAt, ct)).ToString("yyyy-MM-dd HH:mm", CultureInfo.InvariantCulture);
        var (en, ar) = notice switch
        {
            Notice.Booked => ($"The appointment on {when} is confirmed.", $"تم تأكيد الموعد بتاريخ {when}."),
            Notice.Cancelled => ($"The appointment on {when} was cancelled.", $"تم إلغاء الموعد بتاريخ {when}."),
            Notice.CancelledWithRefund => ($"The appointment on {when} was cancelled. The clinic will review the refund.", $"تم إلغاء الموعد بتاريخ {when}. ستراجع العيادة استرداد المبلغ."),
            Notice.Moved => ($"The appointment was moved to {when}.", $"تم نقل الموعد إلى {when}."),
            Notice.PaidTooLate => ($"Your payment arrived, but the time on {when} could not be booked. The clinic will review the refund.", $"وصلت دفعتك، لكن تعذّر حجز الموعد بتاريخ {when}. ستراجع العيادة استرداد المبلغ."),
            Notice.Refunded => ($"Your payment for the appointment on {when} was refunded.", $"تم رد المبلغ المدفوع للموعد بتاريخ {when}."),
            _ => throw new ArgumentOutOfRangeException(nameof(notice)),
        };
        var kind = notice is Notice.PaidTooLate or Notice.Refunded ? NotificationKind.PaymentUpdated : NotificationKind.AppointmentUpdated;
        var body = LocalizedText.Create(en, ar).Value;
        if (patient) Add(await db.Patients.Where(p => p.Id == appointment.PatientId).Select(p => p.UserId).SingleAsync(ct));
        if (doctor) Add(await db.Doctors.Where(d => d.Id == appointment.DoctorId).Select(d => d.UserId).SingleAsync(ct));

        void Add(Guid userId) => db.Notifications.Add(Notification.Create(userId, kind, body, appointment.ConversationId, appointment.Id));
    }

    /// <summary>JSON times may arrive with another offset, or with none, which means UTC.</summary>
    public static DateTime ToUtc(DateTime value) => value.Kind == DateTimeKind.Local ? value.ToUniversalTime() : DateTime.SpecifyKind(value, DateTimeKind.Utc);
}

/// <summary>
/// Reserves a time for ten minutes while the patient pays. A patient has one hold at a time, so a new choice releases the last one.
/// With a conversation id, the booking answers a doctor's request for an appointment.
/// </summary>
public sealed record HoldAppointmentCommand(Guid DoctorId, string SpecialtyKey, Guid BranchId, DateTime StartsAt, Guid? ConversationId)
    : IRequest<Result<AppointmentDto>>, IRetryOnConflict;

public sealed class HoldAppointmentHandler(INabdDb db, AccessRules access, Availability availability, BookingChanges changes, TimeProvider clock)
    : IRequestHandler<HoldAppointmentCommand, Result<AppointmentDto>>
{
    public async Task<Result<AppointmentDto>> Handle(HoldAppointmentCommand c, CancellationToken ct)
    {
        var (now, startsAt) = (clock.GetUtcNow().UtcDateTime, BookingChanges.ToUtc(c.StartsAt));
        if (await access.OwnPatientIdAsync(ct) is not { } patientId) return Error.Forbidden("appointment.patients_only", "Only patients can book.");
        var specialty = await db.Specialties.FirstOrDefaultAsync(s => s.Key == c.SpecialtyKey && s.IsActive && s.IsBookable, ct);
        if (specialty is null) return AppointmentErrors.NotBookable;
        var doctor = await db.Doctors.Include(d => d.Specialties).FirstOrDefaultAsync(d => d.Id == c.DoctorId && d.IsActive, ct);
        if (doctor is null) return ClinicErrors.DoctorNotFound;

        Conversation? conversation = null;
        if (c.ConversationId is { } conversationId)
        {
            conversation = await (await access.ConversationsAsync(ct)).FirstOrDefaultAsync(x => x.Id == conversationId, ct);
            if (conversation is null) return AppointmentErrors.ConversationNotFound;
            if (conversation.SpecialtyId != specialty.Id) return Error.Validation("conversation.appointment_mismatch", "Book in the same specialty as the conversation.");
        }

        var held = await db.Appointments.Where(a => a.PatientId == patientId && a.Status == AppointmentStatus.Held).ToListAsync(ct);
        var same = held.FirstOrDefault(a => a.IsHeldAt(now) && a.DoctorId == doctor.Id && a.SpecialtyId == specialty.Id && a.BranchId == c.BranchId
            && a.StartsAt == startsAt && a.ConversationId == c.ConversationId);
        if (same is not null) return await db.ReadAsync(same.Id, ct);

        var slot = await availability.FindAsync(doctor.Id, c.BranchId, startsAt, ct, [.. held.Select(a => a.Id)]);
        if (slot.IsFailure) return slot.Error;
        if (await changes.IsPatientBusyAsync(patientId, slot.Value, null, ct)) return AppointmentErrors.PatientBusy;

        // Saved first, because the database would refuse the new hold while the old one still takes up the time.
        foreach (var old in held) await changes.ReleaseHoldAsync(old, ct);
        await changes.ReleaseExpiredHoldsAsync(doctor.Id, startsAt, ct);
        await db.SaveChangesAsync(ct);

        var minutes = (int)(slot.Value.EndsAt - slot.Value.StartsAt).TotalMinutes;
        var created = Appointment.Hold(patientId, doctor, specialty.Id, c.BranchId, startsAt, minutes, c.ConversationId, now);
        if (created.IsFailure) return created.Error;
        var linked = conversation?.LinkAppointment(created.Value);
        if (linked is { IsFailure: true }) return linked.Error;
        db.Appointments.Add(created.Value);
        await db.SaveChangesAsync(ct);
        return await db.ReadAsync(created.Value.Id, ct);
    }
}

/// <summary>The patient's own bookings. Times that were only held and never paid are left out, except the current one.</summary>
public sealed record ListMyAppointmentsQuery : IRequest<Result<IReadOnlyCollection<AppointmentDto>>>;

/// <summary>For doctors and admins, by the clinic's calendar days. Doctors see their own.</summary>
public sealed record ListAppointmentsQuery(DateOnly? From, DateOnly? To, Guid? DoctorId) : IRequest<Result<IReadOnlyCollection<AppointmentDto>>>;

public sealed record GetAppointmentQuery(Guid Id) : IRequest<Result<AppointmentDto>>;

public sealed class AppointmentQueriesHandler(INabdDb db, AccessRules access, Availability availability, TimeProvider clock)
    : IRequestHandler<ListMyAppointmentsQuery, Result<IReadOnlyCollection<AppointmentDto>>>,
      IRequestHandler<ListAppointmentsQuery, Result<IReadOnlyCollection<AppointmentDto>>>,
      IRequestHandler<GetAppointmentQuery, Result<AppointmentDto>>
{
    private const int MaxDays = 62;

    public async Task<Result<IReadOnlyCollection<AppointmentDto>>> Handle(ListMyAppointmentsQuery q, CancellationToken ct)
    {
        var now = clock.GetUtcNow().UtcDateTime;
        return await (await access.AppointmentsAsync(ct))
            .Where(a => a.ConfirmedAt != null || (a.Status == AppointmentStatus.Held && a.HoldExpiresAt > now)).ToDtos(db).ToArrayAsync(ct);
    }

    public async Task<Result<IReadOnlyCollection<AppointmentDto>>> Handle(ListAppointmentsQuery q, CancellationToken ct)
    {
        var first = q.From ?? await availability.TodayAsync(ct);
        var last = q.To ?? first;
        if (last < first || last.DayNumber - first.DayNumber > MaxDays) return Error.Validation("appointment.range", $"Choose a range of up to {MaxDays} days.");
        var (from, to) = await availability.RangeAsync(first, last, ct);
        return await (await access.AppointmentsAsync(ct))
            .Where(a => a.ConfirmedAt != null && a.StartsAt >= from && a.StartsAt < to && (q.DoctorId == null || a.DoctorId == q.DoctorId)).ToDtos(db).ToArrayAsync(ct);
    }

    public async Task<Result<AppointmentDto>> Handle(GetAppointmentQuery q, CancellationToken ct) =>
        await (await access.AppointmentsAsync(ct)).Where(a => a.Id == q.Id).ToDtos(db).FirstOrDefaultAsync(ct) is { } found ? found : AppointmentErrors.NotFound;
}

/// <summary>Patients, the doctor and admins may cancel until the visit starts. A paid booking is put on the admins' refund list.</summary>
public sealed record CancelAppointmentCommand(Guid Id, string? Reason) : IRequest<Result<AppointmentDto>>, IRetryOnConflict;

public sealed class CancelAppointmentValidator : AbstractValidator<CancelAppointmentCommand>
{
    public CancelAppointmentValidator() => RuleFor(x => x.Reason).MaximumLength(TextLength.Medium);
}

public sealed class CancelAppointmentHandler(INabdDb db, AccessRules access, BookingChanges changes, ICurrentUser user, TimeProvider clock)
    : IRequestHandler<CancelAppointmentCommand, Result<AppointmentDto>>
{
    public async Task<Result<AppointmentDto>> Handle(CancelAppointmentCommand c, CancellationToken ct)
    {
        var appointment = await (await access.AppointmentsAsync(ct)).FirstOrDefaultAsync(a => a.Id == c.Id, ct);
        if (appointment is null) return AppointmentErrors.NotFound;
        if (await db.IsInQueueAsync(appointment.Id, ct)) return AppointmentErrors.InQueue;

        var wasConfirmed = appointment.Status == AppointmentStatus.Confirmed;
        var cancelled = appointment.Cancel(c.Reason, clock.GetUtcNow().UtcDateTime);
        if (cancelled.IsFailure) return cancelled.Error;
        await changes.SyncConversationAsync(appointment, ct);
        var paid = await db.Payments.Where(p => p.AppointmentId == appointment.Id && p.Status == PaymentStatus.Paid).ToListAsync(ct);
        paid.ForEach(p => p.FlagForRefund());
        if (wasConfirmed)
        {
            // Nobody needs a message about their own action, except the patient when money is involved.
            await changes.NotifyAsync(appointment, paid.Count > 0 ? Notice.CancelledWithRefund : Notice.Cancelled,
                patient: user.Role != UserRole.Patient || paid.Count > 0, doctor: false, ct);
            await changes.NotifyAsync(appointment, Notice.Cancelled, patient: false, doctor: user.Role != UserRole.Doctor, ct);
        }

        await db.SaveChangesAsync(ct);
        return await db.ReadAsync(appointment.Id, ct);
    }
}

/// <summary>Moves a confirmed booking to another free time with the same doctor. What was paid stays valid.</summary>
public sealed record RescheduleAppointmentCommand(Guid Id, Guid BranchId, DateTime StartsAt) : IRequest<Result<AppointmentDto>>, IRetryOnConflict;

public sealed class RescheduleAppointmentHandler(INabdDb db, AccessRules access, Availability availability, BookingChanges changes, ICurrentUser user, TimeProvider clock)
    : IRequestHandler<RescheduleAppointmentCommand, Result<AppointmentDto>>
{
    public async Task<Result<AppointmentDto>> Handle(RescheduleAppointmentCommand c, CancellationToken ct)
    {
        var startsAt = BookingChanges.ToUtc(c.StartsAt);
        var appointment = await (await access.AppointmentsAsync(ct)).FirstOrDefaultAsync(a => a.Id == c.Id, ct);
        if (appointment is null) return AppointmentErrors.NotFound;
        if (await db.IsInQueueAsync(appointment.Id, ct)) return AppointmentErrors.InQueue;
        var slot = await availability.FindAsync(appointment.DoctorId, c.BranchId, startsAt, ct, appointment.Id);
        if (slot.IsFailure) return slot.Error;
        if (await changes.IsPatientBusyAsync(appointment.PatientId, slot.Value, appointment.Id, ct)) return AppointmentErrors.PatientBusy;
        await changes.ReleaseExpiredHoldsAsync(appointment.DoctorId, startsAt, ct);
        await db.SaveChangesAsync(ct);

        var moved = appointment.Reschedule(c.BranchId, startsAt, (int)(slot.Value.EndsAt - slot.Value.StartsAt).TotalMinutes, clock.GetUtcNow().UtcDateTime);
        if (moved.IsFailure) return moved.Error;
        await changes.NotifyAsync(appointment, Notice.Moved, user.Role != UserRole.Patient, user.Role != UserRole.Doctor, ct);
        await db.SaveChangesAsync(ct);
        return await db.ReadAsync(appointment.Id, ct);
    }
}

/// <summary>Closes a visit that did not go through the queue, or marks that the patient did not come.</summary>
public sealed record CloseAppointmentCommand(Guid Id, bool Attended) : IRequest<Result<AppointmentDto>>;

public sealed class CloseAppointmentHandler(INabdDb db, AccessRules access, Availability availability, TimeProvider clock)
    : IRequestHandler<CloseAppointmentCommand, Result<AppointmentDto>>
{
    public async Task<Result<AppointmentDto>> Handle(CloseAppointmentCommand c, CancellationToken ct)
    {
        var appointment = await (await access.AppointmentsAsync(ct)).FirstOrDefaultAsync(a => a.Id == c.Id, ct);
        if (appointment is null) return AppointmentErrors.NotFound;
        if (await db.IsInQueueAsync(appointment.Id, ct)) return AppointmentErrors.InQueue;
        if (await availability.LocalDateAsync(appointment.StartsAt, ct) > await availability.TodayAsync(ct))
            return Error.Conflict("appointment.not_started", "The appointment has not started yet.");
        var closed = c.Attended ? appointment.Complete() : appointment.MarkNoShow(clock.GetUtcNow().UtcDateTime);
        if (closed.IsFailure) return closed.Error;
        await db.SaveChangesAsync(ct);
        return await db.ReadAsync(appointment.Id, ct);
    }
}

/// <summary>Run by a background job for one clinic. The short wait lets a payment finish that started just in time.</summary>
public sealed record ExpireHoldsCommand : IRequest<int>, IRetryOnConflict
{
    public static readonly TimeSpan PaymentGrace = TimeSpan.FromMinutes(2);
}

public sealed class ExpireHoldsHandler(INabdDb db, BookingChanges changes, TimeProvider clock) : IRequestHandler<ExpireHoldsCommand, int>
{
    public async Task<int> Handle(ExpireHoldsCommand c, CancellationToken ct)
    {
        var limit = clock.GetUtcNow().UtcDateTime - ExpireHoldsCommand.PaymentGrace;
        var expired = await db.Appointments.Where(a => a.Status == AppointmentStatus.Held && a.HoldExpiresAt <= limit).OrderBy(a => a.HoldExpiresAt).Take(100).ToListAsync(ct);
        foreach (var held in expired) await changes.ReleaseHoldAsync(held, ct);
        if (expired.Count > 0) await db.SaveChangesAsync(ct);
        return expired.Count;
    }
}

internal static class QueueChecks
{
    /// <summary>Waiting, or with the doctor now. A skipped patient has left the line until called again.</summary>
    public static Task<bool> IsInQueueAsync(this INabdDb db, Guid appointmentId, CancellationToken ct) => db.QueueTickets.AnyAsync(
        t => t.AppointmentId == appointmentId && (t.Status == QueueStatus.Waiting || t.Status == QueueStatus.InConsultation), ct);
}
