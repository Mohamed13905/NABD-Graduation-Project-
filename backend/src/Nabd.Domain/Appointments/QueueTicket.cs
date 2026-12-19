namespace Nabd.Domain.Appointments;

public enum QueueStatus { Waiting, InConsultation, Done, Skipped }

public sealed record QueueChanged(Guid DoctorId, Guid BranchId, DateOnly Day) : IDomainEvent;

/// <summary>A patient's place in one doctor's line for one day.</summary>
public sealed class QueueTicket : TenantAggregate
{
    private QueueTicket() { }

    public Guid AppointmentId { get; private set; }
    public Guid DoctorId { get; private set; }
    public Guid PatientId { get; private set; }
    public Guid BranchId { get; private set; }
    public DateOnly Day { get; private set; }
    public int Number { get; private set; }
    public QueueStatus Status { get; private set; }
    public DateTime? CalledAt { get; private set; }
    public DateTime? FinishedAt { get; private set; }

    public static Result<QueueTicket> Issue(Appointment appointment, DateOnly day, int number)
    {
        if (appointment.Status != AppointmentStatus.Confirmed)
            return Error.Conflict("queue.not_confirmed", "Only confirmed appointments can join the queue.");
        if (number < 1) return Error.Validation("queue.number", "Queue numbers start at 1.");
        var t = new QueueTicket
        {
            AppointmentId = appointment.Id,
            DoctorId = appointment.DoctorId,
            PatientId = appointment.PatientId,
            BranchId = appointment.BranchId,
            Day = day,
            Number = number,
        };
        t.Raise(new QueueChanged(t.DoctorId, t.BranchId, t.Day));
        return t;
    }

    public Result Call(DateTime now)
    {
        var moved = Move(QueueStatus.InConsultation, QueueStatus.Waiting, QueueStatus.Skipped);
        if (moved.IsSuccess) CalledAt = now;
        return moved;
    }

    public Result Finish(DateTime now)
    {
        var moved = Move(QueueStatus.Done, QueueStatus.InConsultation);
        if (moved.IsSuccess) FinishedAt = now;
        return moved;
    }

    /// <summary>The patient did not answer. They can still be called later.</summary>
    public Result Skip() => Move(QueueStatus.Skipped, QueueStatus.Waiting, QueueStatus.InConsultation);

    private Result Move(QueueStatus to, params QueueStatus[] from)
    {
        if (!from.Contains(Status)) return Error.Conflict("queue.invalid_step", "This patient's place in the queue has already changed.");
        Status = to;
        Raise(new QueueChanged(DoctorId, BranchId, Day));
        return Result.Success();
    }
}
