using MediatR;
using Microsoft.EntityFrameworkCore;
using Nabd.Application.Clinics;
using Nabd.Domain.Appointments;
using Nabd.Domain.Common;
using Nabd.Domain.Doctors;

namespace Nabd.Application.Appointments;

public sealed record SlotDto(DateTime StartsAt, DateTime EndsAt, Guid BranchId, bool Available);

/// <summary>Turns working hours, which are in the clinic's time zone, into bookable times in UTC.</summary>
public sealed class Availability(INabdDb db, ITenantContext tenant, TimeProvider clock)
{
    public const int DaysAhead = 60;

    private static readonly Error NotOffered = Error.Validation("appointment.slot_invalid", "The doctor does not see patients at this time. Choose one of the listed times.");
    private static readonly Error Taken = Error.Conflict("appointment.slot_taken", "This time was just taken. Choose another one.");

    private TimeZoneInfo? _zone;

    private DateTime Now => clock.GetUtcNow().UtcDateTime;

    public async Task<DateTime> ToLocalAsync(DateTime utc, CancellationToken ct)
    {
        _zone ??= TimeZoneInfo.FindSystemTimeZoneById(await db.Tenants.Where(t => t.Id == tenant.TenantId).Select(t => t.TimeZoneId).SingleAsync(ct));
        return TimeZoneInfo.ConvertTimeFromUtc(utc, _zone);
    }

    public async Task<DateOnly> LocalDateAsync(DateTime utc, CancellationToken ct) => DateOnly.FromDateTime(await ToLocalAsync(utc, ct));
    public Task<DateOnly> TodayAsync(CancellationToken ct) => LocalDateAsync(Now, ct);

    /// <summary>The UTC moments when the first day starts and the last day ends.</summary>
    public async Task<(DateTime From, DateTime To)> RangeAsync(DateOnly first, DateOnly last, CancellationToken ct)
    {
        await TodayAsync(ct);
        return (StartOfDay(first), StartOfDay(last.AddDays(1)));
    }

    /// <summary>Every time the doctor offers in these days, from now on. Bookings in <paramref name="ignored"/> do not count as busy.</summary>
    public async Task<List<SlotDto>> SlotsAsync(Guid doctorId, DateOnly first, DateOnly last, CancellationToken ct, params Guid[] ignored)
    {
        var (now, today) = (Now, await TodayAsync(ct));
        if (first < today) first = today;
        if (last > today.AddDays(DaysAhead)) last = today.AddDays(DaysAhead);
        if (last < first) return [];

        var schedules = await db.Doctors.AsNoTracking().Where(d => d.Id == doctorId && d.IsActive).SelectMany(d => d.Schedules)
            .Where(s => db.Branches.Any(b => b.Id == s.BranchId && b.IsActive)).ToListAsync(ct);
        var (from, to) = (StartOfDay(first), StartOfDay(last.AddDays(1)));
        var busy = await db.Appointments.AsNoTracking()
            .Where(a => a.DoctorId == doctorId && a.StartsAt < to && a.EndsAt > from && !ignored.Contains(a.Id))
            .Where(a => a.Status == AppointmentStatus.Confirmed || (a.Status == AppointmentStatus.Held && a.HoldExpiresAt > now))
            .Select(a => new { a.StartsAt, a.EndsAt }).ToListAsync(ct);

        var slots = new List<SlotDto>();
        for (var day = first; day <= last; day = day.AddDays(1))
            foreach (var schedule in schedules.Where(s => s.Day == day.DayOfWeek))
                foreach (var time in schedule.SlotStarts())
                {
                    // When clocks go forward, this local time does not exist on that day.
                    var local = day.ToDateTime(time);
                    if (_zone!.IsInvalidTime(local)) continue;
                    var start = TimeZoneInfo.ConvertTimeToUtc(local, _zone);
                    if (start <= now) continue;
                    var end = start.AddMinutes(schedule.SlotMinutes);
                    slots.Add(new(start, end, schedule.BranchId, !busy.Any(b => b.StartsAt < end && b.EndsAt > start)));
                }

        return [.. slots.OrderBy(s => s.StartsAt)];
    }

    /// <summary>Checks that a time sent by a client is really one of the doctor's free times.</summary>
    public async Task<Result<SlotDto>> FindAsync(Guid doctorId, Guid branchId, DateTime startsAt, CancellationToken ct, params Guid[] ignored)
    {
        var day = await LocalDateAsync(startsAt, ct);
        var slot = (await SlotsAsync(doctorId, day, day, ct, ignored)).FirstOrDefault(s => s.StartsAt == startsAt && s.BranchId == branchId);
        return slot is null ? NotOffered : slot.Available ? slot : Taken;
    }

    private DateTime StartOfDay(DateOnly day)
    {
        var local = day.ToDateTime(TimeOnly.MinValue);
        // In Cairo the clocks go forward at midnight, so one day a year starts at 01:00.
        while (_zone!.IsInvalidTime(local)) local = local.AddMinutes(30);
        return TimeZoneInfo.ConvertTimeToUtc(local, _zone);
    }
}

public sealed record ListSlotsQuery(Guid DoctorId, Guid? BranchId, DateOnly Date) : IRequest<Result<IReadOnlyCollection<SlotDto>>>;

/// <summary>Days in the next two months when the doctor still has a free time.</summary>
public sealed record ListDatesQuery(Guid DoctorId, Guid? BranchId) : IRequest<Result<IReadOnlyCollection<DateOnly>>>;

public sealed class SlotsHandler(INabdDb db, Availability availability)
    : IRequestHandler<ListSlotsQuery, Result<IReadOnlyCollection<SlotDto>>>, IRequestHandler<ListDatesQuery, Result<IReadOnlyCollection<DateOnly>>>
{
    public async Task<Result<IReadOnlyCollection<SlotDto>>> Handle(ListSlotsQuery q, CancellationToken ct)
    {
        if (!await ExistsAsync(q.DoctorId, ct)) return ClinicErrors.DoctorNotFound;
        return (await availability.SlotsAsync(q.DoctorId, q.Date, q.Date, ct)).Where(s => q.BranchId is null || s.BranchId == q.BranchId).ToArray();
    }

    public async Task<Result<IReadOnlyCollection<DateOnly>>> Handle(ListDatesQuery q, CancellationToken ct)
    {
        if (!await ExistsAsync(q.DoctorId, ct)) return ClinicErrors.DoctorNotFound;
        var today = await availability.TodayAsync(ct);
        var dates = new SortedSet<DateOnly>();
        foreach (var s in await availability.SlotsAsync(q.DoctorId, today, today.AddDays(Availability.DaysAhead), ct))
            if (s.Available && (q.BranchId is null || s.BranchId == q.BranchId)) dates.Add(await availability.LocalDateAsync(s.StartsAt, ct));
        return dates.ToArray();
    }

    private Task<bool> ExistsAsync(Guid doctorId, CancellationToken ct) => db.Doctors.AnyAsync(d => d.Id == doctorId && d.IsActive, ct);
}
