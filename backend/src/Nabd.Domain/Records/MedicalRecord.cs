using Nabd.Domain.Doctors;

namespace Nabd.Domain.Records;

/// <summary>What a doctor recorded at one visit.</summary>
public sealed class MedicalRecord : TenantAggregate
{
    private MedicalRecord() { }

    public Guid PatientId { get; private set; }
    public Guid DoctorId { get; private set; }
    public Guid SpecialtyId { get; private set; }
    public Guid? AppointmentId { get; private set; }
    public DateOnly VisitDate { get; private set; }
    public string Diagnosis { get; private set; } = null!;
    public string? Notes { get; private set; }

    public static Result<MedicalRecord> Create(
        Guid patientId, Doctor doctor, Guid specialtyId, Guid? appointmentId, DateOnly visitDate, string diagnosis, string? notes)
    {
        if (!doctor.IsActive) return DoctorErrors.Inactive;
        if (!doctor.PractisesIn(specialtyId)) return DoctorErrors.WrongSpecialty;
        if (Text.Clean(diagnosis) is not { } clean) return Error.Validation("record.diagnosis", "Enter the diagnosis.");
        return new MedicalRecord
        {
            PatientId = patientId,
            DoctorId = doctor.Id,
            SpecialtyId = specialtyId,
            AppointmentId = appointmentId,
            VisitDate = visitDate,
            Diagnosis = clean,
            Notes = Text.Clean(notes),
        };
    }

    public Result Amend(Doctor doctor, string diagnosis, string? notes)
    {
        if (doctor.Id != DoctorId) return Error.Forbidden("record.not_author", "Only the doctor who wrote this record can change it.");
        if (Text.Clean(diagnosis) is not { } clean) return Error.Validation("record.diagnosis", "Enter the diagnosis.");
        (Diagnosis, Notes) = (clean, Text.Clean(notes));
        return Result.Success();
    }
}
