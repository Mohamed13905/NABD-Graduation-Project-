using Nabd.Domain.Doctors;

namespace Nabd.Domain.Records;

public enum PrescriptionStatus { Active, Superseded, Cancelled }
public enum OrderedTestKind { Lab, Radiology }

public sealed record MedicationInput(string Name, string Dosage, string Frequency, string? Duration, string? Instructions);
public sealed record OrderedTestInput(string Name, OrderedTestKind Kind);

/// <summary>
/// A prescription's content never changes once issued. A correction creates the next version and keeps the old one.
/// All versions share a <see cref="SeriesId"/>.
/// </summary>
public sealed class Prescription : TenantAggregate
{
    private readonly List<PrescriptionItem> _items = [];
    private readonly List<OrderedTest> _tests = [];

    private Prescription() { }

    public Guid SeriesId { get; private set; }
    public int Version { get; private set; }
    public PrescriptionStatus Status { get; private set; }
    public Guid PatientId { get; private set; }
    public Guid DoctorId { get; private set; }
    public Guid SpecialtyId { get; private set; }
    public Guid? MedicalRecordId { get; private set; }
    public DateTime IssuedAt { get; private set; }
    public string Diagnosis { get; private set; } = null!;
    public string? Notes { get; private set; }

    /// <summary>Why this version replaced the one before it.</summary>
    public string? RevisionReason { get; private set; }
    public string? CancellationReason { get; private set; }
    public IReadOnlyCollection<PrescriptionItem> Items => _items;
    public IReadOnlyCollection<OrderedTest> Tests => _tests;

    public static Result<Prescription> Issue(
        Guid patientId, Doctor doctor, Guid specialtyId, Guid? medicalRecordId, string diagnosis, string? notes,
        IReadOnlyCollection<MedicationInput> medications, IReadOnlyCollection<OrderedTestInput> tests, DateTime now)
    {
        if (!doctor.IsActive) return DoctorErrors.Inactive;
        if (!doctor.PractisesIn(specialtyId)) return DoctorErrors.WrongSpecialty;
        var first = new Prescription
        {
            SeriesId = SequentialGuid.NewGuid(),
            Version = 1,
            PatientId = patientId,
            DoctorId = doctor.Id,
            SpecialtyId = specialtyId,
            MedicalRecordId = medicalRecordId,
        };
        return first.Fill(diagnosis, notes, medications, tests, now);
    }

    /// <summary>Returns the next version and marks this one as superseded.</summary>
    public Result<Prescription> Revise(
        Doctor doctor, string reason, string diagnosis, string? notes,
        IReadOnlyCollection<MedicationInput> medications, IReadOnlyCollection<OrderedTestInput> tests, DateTime now)
    {
        var check = CheckChange(doctor, reason);
        if (check.IsFailure) return check.Error;
        var next = new Prescription
        {
            SeriesId = SeriesId,
            Version = Version + 1,
            PatientId = PatientId,
            DoctorId = DoctorId,
            SpecialtyId = SpecialtyId,
            MedicalRecordId = MedicalRecordId,
            RevisionReason = reason.Trim(),
        }.Fill(diagnosis, notes, medications, tests, now);
        if (next.IsSuccess) Status = PrescriptionStatus.Superseded;
        return next;
    }

    public Result Cancel(Doctor doctor, string reason)
    {
        var check = CheckChange(doctor, reason);
        if (check.IsFailure) return check;
        (Status, CancellationReason) = (PrescriptionStatus.Cancelled, reason.Trim());
        return Result.Success();
    }

    private Result CheckChange(Doctor doctor, string reason)
    {
        if (!doctor.IsActive) return DoctorErrors.Inactive;
        if (doctor.Id != DoctorId) return Error.Forbidden("prescription.not_author", "Only the doctor who wrote this prescription can change it.");
        if (Status != PrescriptionStatus.Active) return Error.Conflict("prescription.not_active", "Only the current version can be changed.");
        return Text.Clean(reason) is null ? Error.Validation("prescription.reason", "Enter the reason for the change.") : Result.Success();
    }

    private Result<Prescription> Fill(
        string diagnosis, string? notes, IReadOnlyCollection<MedicationInput> medications, IReadOnlyCollection<OrderedTestInput> tests, DateTime now)
    {
        if (Text.Clean(diagnosis) is not { } clean) return Error.Validation("prescription.diagnosis", "Enter the diagnosis.");
        if (medications.Count == 0 && tests.Count == 0) return Error.Validation("prescription.empty", "Add a medication or a test.");
        if (medications.Any(m => Text.Clean(m.Name) is null || Text.Clean(m.Dosage) is null || Text.Clean(m.Frequency) is null))
            return Error.Validation("prescription.medication", "Every medication needs a name, dosage and frequency.");
        if (tests.Any(t => Text.Clean(t.Name) is null)) return Error.Validation("prescription.test", "Every test needs a name.");

        (Status, Diagnosis, Notes, IssuedAt) = (PrescriptionStatus.Active, clean, Text.Clean(notes), now);
        _items.AddRange(medications.Select((m, i) => new PrescriptionItem(Id, i + 1, m)));
        _tests.AddRange(tests.Select(t => new OrderedTest(Id, t)));
        return this;
    }
}

public sealed class PrescriptionItem : TenantEntity
{
    private PrescriptionItem() { }

    internal PrescriptionItem(Guid prescriptionId, int position, MedicationInput m)
    {
        (PrescriptionId, Position) = (prescriptionId, position);
        (Name, Dosage, Frequency) = (m.Name.Trim(), m.Dosage.Trim(), m.Frequency.Trim());
        (Duration, Instructions) = (Text.Clean(m.Duration), Text.Clean(m.Instructions));
    }

    public Guid PrescriptionId { get; private set; }
    public int Position { get; private set; }
    public string Name { get; private set; } = null!;
    public string Dosage { get; private set; } = null!;
    public string Frequency { get; private set; } = null!;
    public string? Duration { get; private set; }
    public string? Instructions { get; private set; }
}

public sealed class OrderedTest : TenantEntity
{
    private OrderedTest() { }
    internal OrderedTest(Guid prescriptionId, OrderedTestInput t) => (PrescriptionId, Name, Kind) = (prescriptionId, t.Name.Trim(), t.Kind);

    public Guid PrescriptionId { get; private set; }
    public string Name { get; private set; } = null!;
    public OrderedTestKind Kind { get; private set; }
}
