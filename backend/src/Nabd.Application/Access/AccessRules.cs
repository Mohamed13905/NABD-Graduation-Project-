using Microsoft.EntityFrameworkCore;
using Nabd.Application.Auth;
using Nabd.Domain.Appointments;
using Nabd.Domain.Catalogue;
using Nabd.Domain.Conversations;
using Nabd.Domain.Identity;
using Nabd.Domain.Patients;
using Nabd.Domain.Physiotherapy;
using Nabd.Domain.Records;

namespace Nabd.Application.Access;

/// <summary>
/// What the signed-in user may see, on top of the clinic filter. Handlers start from these queries and never from the raw tables,
/// so a record outside the rules looks the same as one that does not exist.
/// </summary>
public sealed class AccessRules(INabdDb db, ICurrentUser user)
{
    private Guid? _patientId;
    private (Guid Id, Guid[] SpecialtyIds)? _doctor;

    private bool IsPatient => user is { IsSignedIn: true, Role: UserRole.Patient };
    private bool IsDoctor => user is { IsSignedIn: true, Role: UserRole.Doctor };
    private bool IsAdmin => user is { IsSignedIn: true, Role: UserRole.Admin or UserRole.PlatformAdmin };

    /// <summary>Patients see their own, doctors the ones booked with them, admins all.</summary>
    public async Task<IQueryable<Appointment>> AppointmentsAsync(CancellationToken ct)
    {
        await LoadAsync(ct);
        return db.Appointments.Where(a => IsAdmin || (IsPatient && a.PatientId == _patientId) || (IsDoctor && a.DoctorId == DoctorId));
    }

    /// <summary>
    /// Patients see their own. Doctors see ended conversations in their specialties, unless assigned to a colleague.
    /// Admins see emergencies only.
    /// </summary>
    public async Task<IQueryable<Conversation>> ConversationsAsync(CancellationToken ct)
    {
        await LoadAsync(ct);
        return Conversations();
    }

    /// <summary>
    /// Patients see themselves. Doctors see people who have visited or booked them, whose conversation they may review,
    /// or who sent a file to one of their specialties.
    /// </summary>
    public async Task<IQueryable<Patient>> PatientsAsync(CancellationToken ct)
    {
        await LoadAsync(ct);
        return Patients();
    }

    /// <summary>Doctors see records of their own patients, and only from their specialties.</summary>
    public async Task<IQueryable<MedicalRecord>> MedicalRecordsAsync(CancellationToken ct)
    {
        await LoadAsync(ct);
        var patients = Patients();
        return db.MedicalRecords.Where(r => patients.Any(p => p.Id == r.PatientId) && (IsPatient || SpecialtyIds.Contains(r.SpecialtyId)));
    }

    public async Task<IQueryable<Prescription>> PrescriptionsAsync(CancellationToken ct)
    {
        await LoadAsync(ct);
        var patients = Patients();
        return db.Prescriptions.Where(r => patients.Any(p => p.Id == r.PatientId) && (IsPatient || SpecialtyIds.Contains(r.SpecialtyId)));
    }

    /// <summary>Doctors see files sent to their specialty for review, files inside conversations they may review, and files in their own messages.</summary>
    public async Task<IQueryable<MedicalFile>> MedicalFilesAsync(CancellationToken ct)
    {
        await LoadAsync(ct);
        var conversations = Conversations();
        return db.MedicalFiles.Where(f =>
            (IsPatient && f.PatientId == _patientId)
            || (IsDoctor && f.Kind != MedicalFileKind.ChatAttachment && f.SpecialtyId != null && SpecialtyIds.Contains(f.SpecialtyId.Value))
            || (IsDoctor && conversations.Any(c => c.Messages.Any(m => m.MedicalFileId == f.Id)))
            || (IsDoctor && db.DirectMessages.Any(m => m.MedicalFileId == f.Id && m.DoctorId == DoctorId)));
    }

    /// <summary>Patients see their own exercises. Doctors see their specialties' exercises for patients they may see.</summary>
    public async Task<IQueryable<ExercisePrescription>> ExercisePrescriptionsAsync(CancellationToken ct)
    {
        await LoadAsync(ct);
        var patients = Patients();
        return db.ExercisePrescriptions.Where(e => patients.Any(p => p.Id == e.PatientId) && (IsPatient || SpecialtyIds.Contains(e.SpecialtyId)));
    }

    /// <summary>Patients see their own sessions. Doctors see their specialties' sessions for patients they may see.</summary>
    public async Task<IQueryable<PhysioSession>> PhysioSessionsAsync(CancellationToken ct)
    {
        await LoadAsync(ct);
        var patients = Patients();
        return db.PhysioSessions.Where(x => patients.Any(p => p.Id == x.PatientId) && (IsPatient || SpecialtyIds.Contains(x.SpecialtyId)));
    }

    /// <summary>Doctors in a physical therapy specialty, and patients with a confirmed or completed visit to one.</summary>
    public async Task<bool> CanUsePhysicalTherapyAsync(CancellationToken ct)
    {
        await LoadAsync(ct);
        if (IsPatient) return await Me.PhysioPatients(db).AnyAsync(id => id == _patientId, ct);
        return IsDoctor && await db.Specialties.AnyAsync(s => s.Module == SpecialtyModule.PhysicalTherapy && SpecialtyIds.Contains(s.Id), ct);
    }

    /// <summary>The signed-in doctor's id, or nothing for other roles.</summary>
    public async Task<Guid?> OwnDoctorIdAsync(CancellationToken ct)
    {
        await LoadAsync(ct);
        return DoctorId;
    }

    /// <summary>The signed-in patient's id, or nothing for other roles.</summary>
    public async Task<Guid?> OwnPatientIdAsync(CancellationToken ct)
    {
        await LoadAsync(ct);
        return _patientId;
    }

    private Guid? DoctorId => _doctor?.Id;
    private Guid[] SpecialtyIds => _doctor?.SpecialtyIds ?? [];

    private IQueryable<Conversation> Conversations() => db.Conversations.Where(c =>
        (IsPatient && c.PatientId == _patientId)
        || (IsDoctor && SpecialtyIds.Contains(c.SpecialtyId) && c.Review != null && (c.Review.AssignedDoctorId == null || c.Review.AssignedDoctorId == DoctorId))
        || (IsAdmin && c.EmergencyRaisedAt != null));

    private IQueryable<Patient> Patients()
    {
        var conversations = Conversations();
        return db.Patients.Where(p =>
            (IsPatient && p.Id == _patientId)
            || (IsDoctor && (conversations.Any(c => c.PatientId == p.Id)
                || db.Appointments.Any(a => a.PatientId == p.Id && a.DoctorId == DoctorId
                    && (a.Status == AppointmentStatus.Confirmed || a.Status == AppointmentStatus.Completed || a.Status == AppointmentStatus.NoShow))
                || db.MedicalFiles.Any(f => f.PatientId == p.Id && f.Kind != MedicalFileKind.ChatAttachment && f.SpecialtyId != null && SpecialtyIds.Contains(f.SpecialtyId.Value)))));
    }

    private async Task LoadAsync(CancellationToken ct)
    {
        if (IsPatient) _patientId ??= await db.Patients.Where(p => p.UserId == user.UserId).Select(p => p.Id).SingleAsync(ct);
        if (IsDoctor && _doctor is null)
        {
            var d = await db.Doctors.Where(d => d.UserId == user.UserId && d.IsActive)
                .Select(d => new { d.Id, Keys = d.Specialties.Select(s => s.SpecialtyId).ToList() }).SingleOrDefaultAsync(ct);
            if (d is not null) _doctor = (d.Id, [.. d.Keys]);
        }
    }
}
