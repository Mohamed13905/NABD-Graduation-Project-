using Nabd.Domain.Catalogue;
using Nabd.Domain.Doctors;

namespace Nabd.Domain.Physiotherapy;

/// <summary>What measured a session. Manual means the patient typed the result.</summary>
public enum TrackingEngine { Manual, MediaPipePose, MoveNet, Yolo, OpenCv }

public static class PhysioErrors
{
    public static readonly Error NotTherapist = Error.Forbidden("physio.not_therapist", "Only physical therapy doctors can do this.");
}

public sealed class Exercise : TenantAggregate
{
    private Exercise() { }

    public string Key { get; private set; } = null!;
    public LocalizedText Name { get; private set; } = null!;
    public LocalizedText Instructions { get; private set; } = null!;

    /// <summary>Joint the camera follows, such as left_knee. Empty when the exercise is not tracked.</summary>
    public string? TrackedJoint { get; private set; }
    public int? MinAngle { get; private set; }
    public int? MaxAngle { get; private set; }
    public bool IsActive { get; private set; } = true;

    public static Result<Exercise> Create(string key, LocalizedText name, LocalizedText instructions)
    {
        if (!Text.IsKey(key)) return Error.Validation("exercise.key", "Use lowercase letters, digits and underscores, starting with a letter.");
        return new Exercise { Key = key, Name = name, Instructions = instructions };
    }

    public Result SetTracking(string joint, int minAngle, int maxAngle)
    {
        if (!Text.IsKey(joint)) return Error.Validation("exercise.joint", "Enter a valid joint name.");
        if (minAngle < 0 || maxAngle > 360 || minAngle >= maxAngle)
            return Error.Validation("exercise.angles", "Enter a valid angle range from 0 to 360.");
        (TrackedJoint, MinAngle, MaxAngle) = (joint, minAngle, maxAngle);
        return Result.Success();
    }

    public void SetActive(bool isActive) => IsActive = isActive;
}

public sealed class ExercisePrescription : TenantAggregate
{
    private ExercisePrescription() { }

    public Guid PatientId { get; private set; }
    public Guid DoctorId { get; private set; }
    public Guid SpecialtyId { get; private set; }
    public Guid ExerciseId { get; private set; }
    public int Sets { get; private set; }
    public int Reps { get; private set; }
    public bool IsActive { get; private set; } = true;

    public static Result<ExercisePrescription> Create(Guid patientId, Doctor doctor, Specialty specialty, Exercise exercise, int sets, int reps)
    {
        if (!doctor.IsActive) return DoctorErrors.Inactive;
        if (specialty.Module != SpecialtyModule.PhysicalTherapy || !doctor.PractisesIn(specialty.Id)) return PhysioErrors.NotTherapist;
        if (!exercise.IsActive) return Error.Conflict("exercise.inactive", "This exercise is not available.");
        if (sets is < 1 or > 20 || reps is < 1 or > 100) return Error.Validation("exercise.amount", "Enter 1 to 20 sets and 1 to 100 reps.");
        return new ExercisePrescription
        {
            PatientId = patientId,
            DoctorId = doctor.Id,
            SpecialtyId = specialty.Id,
            ExerciseId = exercise.Id,
            Sets = sets,
            Reps = reps,
        };
    }

    public void Stop() => IsActive = false;
}

public sealed record RepMeasurementInput(int RepNumber, string Joint, double Angle, bool IsCorrect, string? Feedback);

/// <summary>One exercise session. A tracked session stores measurements only, never camera images.</summary>
public sealed class PhysioSession : TenantAggregate
{
    public const int MaxMeasurements = 2000;
    private readonly List<RepMeasurement> _measurements = [];

    private PhysioSession() { }

    public Guid PatientId { get; private set; }
    public Guid ExercisePrescriptionId { get; private set; }
    public Guid SpecialtyId { get; private set; }
    public TrackingEngine Engine { get; private set; }
    public DateTime CompletedAt { get; private set; }
    public int SetsDone { get; private set; }
    public int RepsDone { get; private set; }
    public int PainLevel { get; private set; }

    /// <summary>Share of tracked reps done correctly, from 0 to 100. Empty for manual sessions.</summary>
    public int? FormScore { get; private set; }
    public Guid? ConfirmedByDoctorId { get; private set; }
    public DateTime? ConfirmedAt { get; private set; }
    public string? DoctorComment { get; private set; }
    public IReadOnlyCollection<RepMeasurement> Measurements => _measurements;

    public static Result<PhysioSession> Log(
        ExercisePrescription prescription, TrackingEngine engine, int setsDone, int repsDone, int painLevel,
        IReadOnlyCollection<RepMeasurementInput> measurements, DateTime now)
    {
        if (!prescription.IsActive) return Error.Conflict("physio.prescription_inactive", "This exercise is no longer prescribed.");
        if (setsDone is < 1 or > 50 || repsDone is < 0 or > 5000) return Error.Validation("physio.amount", "Enter the sets and reps you did.");
        if (painLevel is < 0 or > 10) return Error.Validation("physio.pain", "Pain must be from 0 to 10.");
        if (engine == TrackingEngine.Manual && measurements.Count > 0)
            return Error.Validation("physio.manual", "A manual session cannot have camera measurements.");
        if (measurements.Count > MaxMeasurements || measurements.Any(m => m.RepNumber < 1 || !Text.IsKey(m.Joint) || m.Angle is not (>= 0 and <= 360)))
            return Error.Validation("physio.measurements", "The camera measurements are not valid.");

        var s = new PhysioSession
        {
            PatientId = prescription.PatientId,
            ExercisePrescriptionId = prescription.Id,
            SpecialtyId = prescription.SpecialtyId,
            Engine = engine,
            CompletedAt = now,
            SetsDone = setsDone,
            RepsDone = repsDone,
            PainLevel = painLevel,
        };
        s._measurements.AddRange(measurements.Select(m => new RepMeasurement(s.Id, m)));
        // A rep counts as correct only if every joint measured in it was.
        var reps = measurements.GroupBy(m => m.RepNumber).ToList();
        if (reps.Count > 0) s.FormScore = (int)Math.Round(100.0 * reps.Count(r => r.All(m => m.IsCorrect)) / reps.Count);
        return s;
    }

    public Result Confirm(Doctor doctor, string? comment, DateTime now)
    {
        if (!doctor.IsActive) return DoctorErrors.Inactive;
        if (!doctor.PractisesIn(SpecialtyId)) return PhysioErrors.NotTherapist;
        if (ConfirmedAt is not null) return Error.Conflict("physio.confirmed", "This session was already reviewed.");
        (ConfirmedByDoctorId, ConfirmedAt, DoctorComment) = (doctor.Id, now, Text.Clean(comment));
        return Result.Success();
    }
}

public sealed class RepMeasurement : TenantEntity
{
    private RepMeasurement() { }

    internal RepMeasurement(Guid sessionId, RepMeasurementInput m) =>
        (PhysioSessionId, RepNumber, Joint, Angle, IsCorrect, Feedback) =
        (sessionId, m.RepNumber, m.Joint, m.Angle, m.IsCorrect, Text.Clean(m.Feedback));

    public Guid PhysioSessionId { get; private set; }
    public int RepNumber { get; private set; }
    public string Joint { get; private set; } = null!;
    public double Angle { get; private set; }
    public bool IsCorrect { get; private set; }
    public string? Feedback { get; private set; }
}
