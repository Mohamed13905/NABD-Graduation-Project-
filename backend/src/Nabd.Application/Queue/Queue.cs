using MediatR;
using Microsoft.EntityFrameworkCore;
using Nabd.Application.Access;
using Nabd.Application.Appointments;
using Nabd.Domain.Appointments;
using Nabd.Domain.Common;
using Nabd.Domain.Identity;

namespace Nabd.Application.Queue;

public sealed record QueueEntryDto(
    Guid Id, int Number, QueueStatus Status, Guid AppointmentId, DateTime StartsAt, Guid BranchId, Guid PatientId, string PatientNameEn, string PatientNameAr);

/// <summary>A patient's own place. It says nothing about the other people in the line except how many are ahead.</summary>
public sealed record MyTicketDto(
    Guid Id, int Number, QueueStatus Status, int Ahead, int? ServingNumber, Guid AppointmentId, Guid DoctorId, string DoctorNameEn, string DoctorNameAr, Guid BranchId);

internal static class QueueErrors
{
    public static readonly Error NotFound = Error.NotFound("queue.not_found", "This queue ticket does not exist.");
    public static readonly Error Busy = Error.Conflict("queue.busy", "Finish the current consultation first.");
    public static readonly Error Empty = Error.Conflict("queue.empty", "No patients are waiting.");
    public static readonly Error ChooseDoctor = Error.Validation("queue.doctor", "Choose a doctor.");
    public static readonly Error WrongDay = Error.Conflict("queue.wrong_day", "This appointment is not today.");
    public static readonly Error TooEarly = Error.Conflict("queue.too_early", "You can check in from one hour before your appointment.");
}

/// <summary>Gives the patient a number when they arrive. Checking in again returns the same number.</summary>
public sealed record CheckInCommand(Guid AppointmentId) : IRequest<Result<Guid>>, IRetryOnConflict;

public sealed class CheckInHandler(INabdDb db, AccessRules access, Availability availability, ICurrentUser user, TimeProvider clock) : IRequestHandler<CheckInCommand, Result<Guid>>
{
    private static readonly TimeSpan PatientsFrom = TimeSpan.FromHours(1);

    public async Task<Result<Guid>> Handle(CheckInCommand c, CancellationToken ct)
    {
        var appointment = await (await access.AppointmentsAsync(ct)).FirstOrDefaultAsync(a => a.Id == c.AppointmentId, ct);
        if (appointment is null) return AppointmentErrors.NotFound;
        var today = await availability.TodayAsync(ct);
        if (await availability.LocalDateAsync(appointment.StartsAt, ct) != today) return QueueErrors.WrongDay;
        var existing = await db.QueueTickets.FirstOrDefaultAsync(t => t.AppointmentId == appointment.Id && t.Day == today, ct);
        if (existing is not null) return existing.Id;
        if (user.Role == UserRole.Patient && clock.GetUtcNow().UtcDateTime < appointment.StartsAt - PatientsFrom) return QueueErrors.TooEarly;

        // Two people arriving together get the same number here. The database refuses the second, and the command runs again.
        var last = await db.QueueTickets.Where(t => t.DoctorId == appointment.DoctorId && t.Day == today).MaxAsync(t => (int?)t.Number, ct) ?? 0;
        var ticket = QueueTicket.Issue(appointment, today, last + 1);
        if (ticket.IsFailure) return ticket.Error;
        db.QueueTickets.Add(ticket.Value);
        await db.SaveChangesAsync(ct);
        return ticket.Value.Id;
    }
}

/// <summary>Today's line. Doctors get their own, and admins choose a doctor.</summary>
public sealed record GetQueueQuery(Guid? DoctorId) : IRequest<Result<IReadOnlyCollection<QueueEntryDto>>>;

public sealed record GetMyTicketsQuery : IRequest<Result<IReadOnlyCollection<MyTicketDto>>>;

public sealed class QueueQueriesHandler(INabdDb db, AccessRules access, Availability availability, ICurrentUser user)
    : IRequestHandler<GetQueueQuery, Result<IReadOnlyCollection<QueueEntryDto>>>, IRequestHandler<GetMyTicketsQuery, Result<IReadOnlyCollection<MyTicketDto>>>
{
    public async Task<Result<IReadOnlyCollection<QueueEntryDto>>> Handle(GetQueueQuery q, CancellationToken ct)
    {
        var doctorId = user.Role == UserRole.Doctor ? await access.OwnDoctorIdAsync(ct) : q.DoctorId;
        if (doctorId is null) return QueueErrors.ChooseDoctor;
        var today = await availability.TodayAsync(ct);
        return await (from t in db.QueueTickets.AsNoTracking()
                      join a in db.Appointments on t.AppointmentId equals a.Id
                      join p in db.Patients on t.PatientId equals p.Id
                      where t.DoctorId == doctorId && t.Day == today
                      orderby t.Number
                      select new QueueEntryDto(t.Id, t.Number, t.Status, a.Id, a.StartsAt, t.BranchId, p.Id, p.Name.En, p.Name.Ar)).ToArrayAsync(ct);
    }

    public async Task<Result<IReadOnlyCollection<MyTicketDto>>> Handle(GetMyTicketsQuery q, CancellationToken ct)
    {
        var (patientId, today) = (await access.OwnPatientIdAsync(ct), await availability.TodayAsync(ct));
        return await (from t in db.QueueTickets.AsNoTracking()
                      join d in db.Doctors on t.DoctorId equals d.Id
                      where t.PatientId == patientId && t.Day == today
                      orderby t.CreatedAt
                      select new MyTicketDto(
                          t.Id, t.Number, t.Status,
                          db.QueueTickets.Count(x => x.DoctorId == t.DoctorId && x.Day == today && x.Number < t.Number && (x.Status == QueueStatus.Waiting || x.Status == QueueStatus.InConsultation)),
                          db.QueueTickets.Where(x => x.DoctorId == t.DoctorId && x.Day == today && x.Status == QueueStatus.InConsultation).Select(x => (int?)x.Number).FirstOrDefault(),
                          t.AppointmentId, d.Id, d.Name.En, d.Name.Ar, t.BranchId)).ToArrayAsync(ct);
    }
}

/// <summary>Calls the waiting patient with the lowest number.</summary>
public sealed record CallNextCommand(Guid? DoctorId) : IRequest<Result>, IRetryOnConflict;

public enum QueueStep { Call, Finish, Skip }

/// <summary>Moves one ticket. Finishing it also completes the visit.</summary>
public sealed record MoveTicketCommand(Guid Id, QueueStep Step) : IRequest<Result>, IRetryOnConflict;

public sealed class QueueStepsHandler(INabdDb db, AccessRules access, Availability availability, ICurrentUser user, TimeProvider clock)
    : IRequestHandler<CallNextCommand, Result>, IRequestHandler<MoveTicketCommand, Result>
{
    public async Task<Result> Handle(CallNextCommand c, CancellationToken ct)
    {
        var doctorId = user.Role == UserRole.Doctor ? await access.OwnDoctorIdAsync(ct) : c.DoctorId;
        if (doctorId is null) return QueueErrors.ChooseDoctor;
        var today = await availability.TodayAsync(ct);
        if (await IsBusyAsync(doctorId.Value, today, ct)) return QueueErrors.Busy;
        var next = await db.QueueTickets.Where(t => t.DoctorId == doctorId && t.Day == today && t.Status == QueueStatus.Waiting).OrderBy(t => t.Number).FirstOrDefaultAsync(ct);
        return next is null ? QueueErrors.Empty : await SaveAsync(next.Call(clock.GetUtcNow().UtcDateTime), ct);
    }

    public async Task<Result> Handle(MoveTicketCommand c, CancellationToken ct)
    {
        var (now, appointments) = (clock.GetUtcNow().UtcDateTime, await access.AppointmentsAsync(ct));
        var ticket = await db.QueueTickets.FirstOrDefaultAsync(t => t.Id == c.Id && appointments.Any(a => a.Id == t.AppointmentId), ct);
        if (ticket is null) return QueueErrors.NotFound;
        if (c.Step == QueueStep.Skip) return await SaveAsync(ticket.Skip(), ct);

        var appointment = await db.Appointments.SingleAsync(a => a.Id == ticket.AppointmentId, ct);
        if (c.Step == QueueStep.Finish)
        {
            var finished = ticket.Finish(now);
            if (finished.IsSuccess && appointment.Status == AppointmentStatus.Confirmed) appointment.Complete();
            return await SaveAsync(finished, ct);
        }

        // A skipped patient may have cancelled, moved the visit or been marked absent since.
        if (appointment.Status != AppointmentStatus.Confirmed || ticket.Day != await availability.TodayAsync(ct)
            || await availability.LocalDateAsync(appointment.StartsAt, ct) != ticket.Day) return QueueErrors.WrongDay;
        if (await IsBusyAsync(ticket.DoctorId, ticket.Day, ct)) return QueueErrors.Busy;
        return await SaveAsync(ticket.Call(now), ct);
    }

    private Task<bool> IsBusyAsync(Guid doctorId, DateOnly day, CancellationToken ct) =>
        db.QueueTickets.AnyAsync(t => t.DoctorId == doctorId && t.Day == day && t.Status == QueueStatus.InConsultation, ct);

    private async Task<Result> SaveAsync(Result step, CancellationToken ct)
    {
        if (step.IsSuccess) await db.SaveChangesAsync(ct);
        return step;
    }
}
