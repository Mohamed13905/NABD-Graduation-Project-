using MediatR;
using Microsoft.EntityFrameworkCore;
using Nabd.Application.Appointments;
using Nabd.Domain.Appointments;
using Nabd.Domain.Common;
using Nabd.Domain.Payments;

namespace Nabd.Application.Clinics;

/// <summary>
/// One day in the clinic's time zone. Total counts confirmed, completed, missed and cancelled visits; holds that never became a booking do not count.
/// Revenue is what was paid for that day's visits and not refunded.
/// </summary>
public sealed record DayStatsDto(DateOnly Date, int Total, int Attended, int NoShow, int Cancelled, decimal Revenue);

/// <summary>Every day from the first to the last, both included, at most a year.</summary>
public sealed record GetStatsQuery(DateOnly From, DateOnly To) : IRequest<Result<DayStatsDto[]>>;

public sealed class GetStatsHandler(INabdDb db, Availability calendar) : IRequestHandler<GetStatsQuery, Result<DayStatsDto[]>>
{
    public const int MaxDays = 366;

    private static readonly AppointmentStatus[] Counted =
        [AppointmentStatus.Confirmed, AppointmentStatus.Completed, AppointmentStatus.NoShow, AppointmentStatus.Cancelled];

    public async Task<Result<DayStatsDto[]>> Handle(GetStatsQuery q, CancellationToken ct)
    {
        if (q.To < q.From || q.To.DayNumber - q.From.DayNumber >= MaxDays)
            return Error.Validation("stats.range", $"Choose up to {MaxDays} days, with the end on or after the start.");

        var (from, to) = await calendar.RangeAsync(q.From, q.To, ct);
        var visits = await db.Appointments.AsNoTracking()
            .Where(a => a.StartsAt >= from && a.StartsAt < to && Counted.Contains(a.Status))
            .Select(a => new
            {
                a.StartsAt,
                a.Status,
                Paid = db.Payments.Where(p => p.AppointmentId == a.Id && p.Status == PaymentStatus.Paid).Sum(p => (decimal?)p.Amount.Amount) ?? 0,
            })
            .ToListAsync(ct);

        var days = new Dictionary<DateOnly, DayStatsDto>();
        for (var day = q.From; day <= q.To; day = day.AddDays(1)) days[day] = new(day, 0, 0, 0, 0, 0);
        foreach (var v in visits)
        {
            var day = await calendar.LocalDateAsync(v.StartsAt, ct);
            var s = days[day];
            days[day] = s with
            {
                Total = s.Total + 1,
                Attended = s.Attended + (v.Status == AppointmentStatus.Completed ? 1 : 0),
                NoShow = s.NoShow + (v.Status == AppointmentStatus.NoShow ? 1 : 0),
                Cancelled = s.Cancelled + (v.Status == AppointmentStatus.Cancelled ? 1 : 0),
                Revenue = s.Revenue + v.Paid,
            };
        }
        return days.Values.ToArray();
    }
}
