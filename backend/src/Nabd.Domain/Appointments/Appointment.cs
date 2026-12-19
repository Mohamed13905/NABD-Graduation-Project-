using Nabd.Domain.Doctors;

namespace Nabd.Domain.Appointments;

public enum AppointmentStatus { Held, Confirmed, Completed, NoShow, Cancelled, Expired }

public sealed record AppointmentHeld(Guid AppointmentId, Guid DoctorId, Guid? ConversationId) : IDomainEvent;
public sealed record AppointmentConfirmed(Guid AppointmentId, Guid DoctorId, Guid PatientId, Guid? ConversationId) : IDomainEvent;

/// <summary>The time is free again, because the booking was cancelled or its hold ran out.</summary>
public sealed record AppointmentReleased(Guid AppointmentId, Guid DoctorId, Guid PatientId, Guid? ConversationId) : IDomainEvent;
public sealed record AppointmentRescheduled(Guid AppointmentId, Guid DoctorId, Guid PatientId, DateTime PreviousStartsAt) : IDomainEvent;

/// <summary>
/// Held → Confirmed → Completed or NoShow. Held may expire, and Held or Confirmed may be cancelled.
/// The database also refuses two live bookings for the same doctor and time.
/// </summary>
public sealed class Appointment : TenantAggregate
{
    public static readonly TimeSpan HoldTime = TimeSpan.FromMinutes(10);

    private static readonly Error HoldExpired = Error.Conflict("appointment.hold_expired", "Your hold has expired. Choose a time again.");
    private static readonly Error Closed = Error.Conflict("appointment.closed", "This appointment can no longer be changed.");

    private Appointment() { }

    public Guid PatientId { get; private set; }
    public Guid DoctorId { get; private set; }
    public Guid SpecialtyId { get; private set; }
    public Guid BranchId { get; private set; }

    /// <summary>Set when a doctor asked for this visit after reviewing an AI conversation.</summary>
    public Guid? ConversationId { get; private set; }
    public DateTime StartsAt { get; private set; }
    public DateTime EndsAt { get; private set; }
    public AppointmentStatus Status { get; private set; }
    public Money Fee { get; private set; } = null!;
    public DateTime? HoldExpiresAt { get; private set; }
    public DateTime? ConfirmedAt { get; private set; }
    public DateTime? CancelledAt { get; private set; }
    public string? CancellationReason { get; private set; }

    /// <summary>The caller must first check that the time is one of the doctor's free slots.</summary>
    public static Result<Appointment> Hold(
        Guid patientId, Doctor doctor, Guid specialtyId, Guid branchId, DateTime startsAt, int minutes, Guid? conversationId, DateTime now)
    {
        if (!doctor.IsActive) return DoctorErrors.Inactive;
        if (!doctor.PractisesIn(specialtyId)) return Error.Validation("appointment.specialty", "The doctor does not work in this specialty.");
        var time = CheckTime(startsAt, minutes, now);
        if (time.IsFailure) return time.Error;
        var a = new Appointment
        {
            PatientId = patientId,
            DoctorId = doctor.Id,
            SpecialtyId = specialtyId,
            BranchId = branchId,
            ConversationId = conversationId,
            StartsAt = startsAt,
            EndsAt = startsAt.AddMinutes(minutes),
            Status = AppointmentStatus.Held,
            Fee = doctor.ConsultationFee,
            HoldExpiresAt = now + HoldTime,
        };
        a.Raise(new AppointmentHeld(a.Id, a.DoctorId, a.ConversationId));
        return a;
    }

    public bool IsHeldAt(DateTime now) => Status == AppointmentStatus.Held && HoldExpiresAt > now;

    /// <summary>
    /// Called after the payment provider confirms payment. Confirming twice changes nothing.
    /// A payment that arrives just after the ten minutes still counts, as long as nobody else has taken the time.
    /// </summary>
    public Result Confirm(DateTime now)
    {
        if (Status == AppointmentStatus.Confirmed) return Result.Success();
        if (Status != AppointmentStatus.Held) return HoldExpired;
        (Status, ConfirmedAt, HoldExpiresAt) = (AppointmentStatus.Confirmed, now, null);
        Raise(new AppointmentConfirmed(Id, DoctorId, PatientId, ConversationId));
        return Result.Success();
    }

    public Result Expire(DateTime now)
    {
        if (Status != AppointmentStatus.Held || HoldExpiresAt > now) return Error.Conflict("appointment.not_expired", "This hold is still valid.");
        (Status, HoldExpiresAt) = (AppointmentStatus.Expired, null);
        Raise(new AppointmentReleased(Id, DoctorId, PatientId, ConversationId));
        return Result.Success();
    }

    public Result Cancel(string? reason, DateTime now)
    {
        if (Status != AppointmentStatus.Held && !IsUpcoming(now)) return Closed;
        (Status, CancelledAt, CancellationReason, HoldExpiresAt) = (AppointmentStatus.Cancelled, now, Text.Clean(reason), null);
        Raise(new AppointmentReleased(Id, DoctorId, PatientId, ConversationId));
        return Result.Success();
    }

    public Result Reschedule(Guid branchId, DateTime startsAt, int minutes, DateTime now)
    {
        if (!IsUpcoming(now)) return Closed;
        var time = CheckTime(startsAt, minutes, now);
        if (time.IsFailure) return time;
        var previous = StartsAt;
        (BranchId, StartsAt, EndsAt) = (branchId, startsAt, startsAt.AddMinutes(minutes));
        Raise(new AppointmentRescheduled(Id, DoctorId, PatientId, previous));
        return Result.Success();
    }

    public Result Complete()
    {
        if (Status != AppointmentStatus.Confirmed) return Error.Conflict("appointment.not_confirmed", "Only a confirmed appointment can be closed.");
        Status = AppointmentStatus.Completed;
        return Result.Success();
    }

    public Result MarkNoShow(DateTime now)
    {
        if (Status != AppointmentStatus.Confirmed) return Error.Conflict("appointment.not_confirmed", "Only a confirmed appointment can be closed.");
        if (now < StartsAt) return Error.Conflict("appointment.not_started", "The appointment has not started yet.");
        Status = AppointmentStatus.NoShow;
        return Result.Success();
    }

    private bool IsUpcoming(DateTime now) => Status == AppointmentStatus.Confirmed && StartsAt > now;

    private static Result CheckTime(DateTime startsAt, int minutes, DateTime now)
    {
        if (startsAt <= now) return Error.Validation("appointment.past", "Choose a time in the future.");
        return minutes is < 5 or > 240 ? Error.Validation("appointment.length", "The appointment length is not valid.") : Result.Success();
    }
}
