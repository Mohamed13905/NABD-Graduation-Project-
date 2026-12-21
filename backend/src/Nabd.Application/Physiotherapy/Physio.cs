using FluentValidation;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Nabd.Application.Access;
using Nabd.Application.Auth;
using Nabd.Domain.Catalogue;
using Nabd.Domain.Common;
using Nabd.Domain.Doctors;
using Nabd.Domain.Engagement;
using Nabd.Domain.Identity;
using Nabd.Domain.Physiotherapy;

namespace Nabd.Application.Physiotherapy;

public sealed record ExerciseDto(
    string Key, string NameEn, string NameAr, string InstructionsEn, string InstructionsAr, string? TrackedJoint, int? MinAngle, int? MaxAngle);

public sealed record ExercisePrescriptionDto(
    Guid Id, Guid PatientId, Guid DoctorId, string DoctorNameEn, string DoctorNameAr, string ExerciseKey, int Sets, int Reps, DateTime CreatedAt);

/// <summary>A logged session. Camera measurements are counted here, not listed.</summary>
public sealed record PhysioSessionDto(
    Guid Id, Guid PatientId, Guid PrescriptionId, string ExerciseKey, TrackingEngine Engine, DateTime CompletedAt,
    int SetsDone, int RepsDone, int PainLevel, int? FormScore, int MeasurementCount, DateTime? ConfirmedAt, string? DoctorComment);

internal static class PhysioRules
{
    public static readonly Error NoBooking = Error.Forbidden("physio.no_booking", "Book a physical therapy appointment first.");
    public static readonly Error PatientNotBooked = Error.Conflict("physio.patient_not_booked", "This patient has no physical therapy visit yet.");
    public static readonly Error PatientNotFound = Error.NotFound("patient.not_found", "Patient not found.");
    public static readonly Error ExerciseNotFound = Error.NotFound("exercise.not_found", "Exercise not found.");
    public static readonly Error PrescriptionNotFound = Error.NotFound("physio.prescription_not_found", "This exercise is not prescribed to you.");
    public static readonly Error SessionNotFound = Error.NotFound("physio.session_not_found", "Session not found.");

    /// <summary>Patients need a confirmed or completed physical therapy visit; doctors a physical therapy specialty.</summary>
    public static async Task<Error?> GateAsync(AccessRules access, ICurrentUser user, CancellationToken ct) =>
        await access.CanUsePhysicalTherapyAsync(ct) ? null : user.Role == UserRole.Patient ? NoBooking : PhysioErrors.NotTherapist;

    /// <summary>Fixed wording, so a notification never carries medical details.</summary>
    public static readonly LocalizedText ExerciseAdded = LocalizedText.Create(
        "Your therapist updated your exercises. Open Smart Physical Therapy to see them.",
        "حدّث أخصائي العلاج الطبيعي تمارينك. افتح العلاج الطبيعي الذكي لتراها.").Value;

    public static readonly LocalizedText SessionReviewed = LocalizedText.Create(
        "Your therapist reviewed an exercise session. Open Smart Physical Therapy to see it.",
        "راجع أخصائي العلاج الطبيعي جلسة تمارين. افتح العلاج الطبيعي الذكي لتراها.").Value;
}

/// <summary>The clinic's active exercises.</summary>
public sealed record ListExercisesQuery : IRequest<Result<ExerciseDto[]>>;

/// <summary>Active exercises, newest first. Patients get their own; doctors may name a patient, or get all they may see.</summary>
public sealed record ListExercisePrescriptionsQuery(Guid? PatientId) : IRequest<Result<ExercisePrescriptionDto[]>>;

/// <summary>A therapist prescribes an exercise. It replaces the same exercise already prescribed to that patient.</summary>
public sealed record PrescribeExerciseCommand(Guid PatientId, string ExerciseKey, int Sets, int Reps) : IRequest<Result<ExercisePrescriptionDto>>;

public sealed class ExercisesHandler(INabdDb db, AccessRules access, ICurrentUser user) :
    IRequestHandler<ListExercisesQuery, Result<ExerciseDto[]>>,
    IRequestHandler<ListExercisePrescriptionsQuery, Result<ExercisePrescriptionDto[]>>,
    IRequestHandler<PrescribeExerciseCommand, Result<ExercisePrescriptionDto>>
{
    public async Task<Result<ExerciseDto[]>> Handle(ListExercisesQuery q, CancellationToken ct)
    {
        if (await PhysioRules.GateAsync(access, user, ct) is { } denied) return denied;
        return await db.Exercises.Where(e => e.IsActive).OrderBy(e => e.Name.En)
            .Select(e => new ExerciseDto(e.Key, e.Name.En, e.Name.Ar, e.Instructions.En, e.Instructions.Ar, e.TrackedJoint, e.MinAngle, e.MaxAngle))
            .ToArrayAsync(ct);
    }

    public async Task<Result<ExercisePrescriptionDto[]>> Handle(ListExercisePrescriptionsQuery q, CancellationToken ct)
    {
        if (await PhysioRules.GateAsync(access, user, ct) is { } denied) return denied;
        var list = (await access.ExercisePrescriptionsAsync(ct)).Where(e => e.IsActive && (q.PatientId == null || e.PatientId == q.PatientId));
        return await Project(list.OrderByDescending(e => e.CreatedAt)).Take(200).ToArrayAsync(ct);
    }

    public async Task<Result<ExercisePrescriptionDto>> Handle(PrescribeExerciseCommand c, CancellationToken ct)
    {
        var doctor = await db.Doctors.Include(d => d.Specialties).SingleOrDefaultAsync(d => d.UserId == user.UserId && d.IsActive, ct);
        if (doctor is null) return DoctorErrors.Inactive;
        var ids = doctor.Specialties.Select(s => s.SpecialtyId).ToList();
        var specialty = await db.Specialties.FirstOrDefaultAsync(s => s.Module == SpecialtyModule.PhysicalTherapy && ids.Contains(s.Id), ct);
        if (specialty is null) return PhysioErrors.NotTherapist;

        var patient = await (await access.PatientsAsync(ct)).Where(p => p.Id == c.PatientId).Select(p => new { p.Id, p.UserId }).FirstOrDefaultAsync(ct);
        if (patient is null) return PhysioRules.PatientNotFound;
        if (!await Me.PhysioPatients(db).AnyAsync(id => id == patient.Id, ct)) return PhysioRules.PatientNotBooked;
        var exercise = await db.Exercises.FirstOrDefaultAsync(e => e.Key == c.ExerciseKey, ct);
        if (exercise is null) return PhysioRules.ExerciseNotFound;

        var created = ExercisePrescription.Create(patient.Id, doctor, specialty, exercise, c.Sets, c.Reps);
        if (created.IsFailure) return created.Error;
        foreach (var old in await db.ExercisePrescriptions.Where(e => e.PatientId == patient.Id && e.ExerciseId == exercise.Id && e.IsActive).ToListAsync(ct))
            old.Stop();
        db.ExercisePrescriptions.Add(created.Value);
        db.Notifications.Add(Notification.Create(patient.UserId, NotificationKind.PhysioUpdated, PhysioRules.ExerciseAdded));
        await db.SaveChangesAsync(ct);
        return await Project(db.ExercisePrescriptions.Where(e => e.Id == created.Value.Id)).SingleAsync(ct);
    }

    private IQueryable<ExercisePrescriptionDto> Project(IQueryable<ExercisePrescription> list) =>
        from e in list
        join d in db.Doctors on e.DoctorId equals d.Id
        join x in db.Exercises on e.ExerciseId equals x.Id
        select new ExercisePrescriptionDto(e.Id, e.PatientId, e.DoctorId, d.Name.En, d.Name.Ar, x.Key, e.Sets, e.Reps, e.CreatedAt);
}

/// <summary>Sessions, newest first. Patients get their own; doctors may name a patient, or get all they may see.</summary>
public sealed record ListPhysioSessionsQuery(Guid? PatientId) : IRequest<Result<PhysioSessionDto[]>>;

/// <summary>
/// The patient logs a finished session. A manual session has no measurements; a tracked one sends the angles the camera measured,
/// never the images.
/// </summary>
public sealed record LogPhysioSessionCommand(
    Guid PrescriptionId, TrackingEngine? Engine, int SetsDone, int RepsDone, int PainLevel,
    IReadOnlyCollection<RepMeasurementInput>? Measurements) : IRequest<Result<PhysioSessionDto>>;

/// <summary>The therapist marks a session reviewed, with an optional comment for the patient.</summary>
public sealed record ConfirmPhysioSessionCommand(Guid Id, string? Comment) : IRequest<Result<PhysioSessionDto>>;

public sealed class LogPhysioSessionValidator : AbstractValidator<LogPhysioSessionCommand>
{
    public LogPhysioSessionValidator()
    {
        RuleFor(x => x.Measurements).Must(m => m is null || m.Count <= PhysioSession.MaxMeasurements)
            .WithMessage($"Send at most {PhysioSession.MaxMeasurements} measurements.");
        RuleForEach(x => x.Measurements).Must(m => m.Feedback is null || m.Feedback.Length <= TextLength.Short)
            .WithMessage("Keep each feedback short.");
    }
}

public sealed class ConfirmPhysioSessionValidator : AbstractValidator<ConfirmPhysioSessionCommand>
{
    public ConfirmPhysioSessionValidator() => RuleFor(x => x.Comment).MaximumLength(TextLength.Medium);
}

public sealed class PhysioSessionsHandler(INabdDb db, AccessRules access, ICurrentUser user, TimeProvider clock) :
    IRequestHandler<ListPhysioSessionsQuery, Result<PhysioSessionDto[]>>,
    IRequestHandler<LogPhysioSessionCommand, Result<PhysioSessionDto>>,
    IRequestHandler<ConfirmPhysioSessionCommand, Result<PhysioSessionDto>>
{
    public async Task<Result<PhysioSessionDto[]>> Handle(ListPhysioSessionsQuery q, CancellationToken ct)
    {
        if (await PhysioRules.GateAsync(access, user, ct) is { } denied) return denied;
        var list = (await access.PhysioSessionsAsync(ct)).Where(s => q.PatientId == null || s.PatientId == q.PatientId);
        return await Project(list.OrderByDescending(s => s.CompletedAt)).Take(200).ToArrayAsync(ct);
    }

    public async Task<Result<PhysioSessionDto>> Handle(LogPhysioSessionCommand c, CancellationToken ct)
    {
        if (await PhysioRules.GateAsync(access, user, ct) is { } denied) return denied;
        var prescription = await (await access.ExercisePrescriptionsAsync(ct)).FirstOrDefaultAsync(e => e.Id == c.PrescriptionId, ct);
        if (prescription is null) return PhysioRules.PrescriptionNotFound;

        var logged = PhysioSession.Log(prescription, c.Engine ?? TrackingEngine.Manual, c.SetsDone, c.RepsDone, c.PainLevel,
            c.Measurements ?? [], clock.GetUtcNow().UtcDateTime);
        if (logged.IsFailure) return logged.Error;
        db.PhysioSessions.Add(logged.Value);
        await db.SaveChangesAsync(ct);
        return await Project(db.PhysioSessions.Where(s => s.Id == logged.Value.Id)).SingleAsync(ct);
    }

    public async Task<Result<PhysioSessionDto>> Handle(ConfirmPhysioSessionCommand c, CancellationToken ct)
    {
        var doctor = await db.Doctors.Include(d => d.Specialties).SingleOrDefaultAsync(d => d.UserId == user.UserId && d.IsActive, ct);
        if (doctor is null) return DoctorErrors.Inactive;
        var session = await (await access.PhysioSessionsAsync(ct)).FirstOrDefaultAsync(s => s.Id == c.Id, ct);
        if (session is null) return PhysioRules.SessionNotFound;

        var confirmed = session.Confirm(doctor, c.Comment, clock.GetUtcNow().UtcDateTime);
        if (confirmed.IsFailure) return confirmed.Error;
        var patientUserId = await db.Patients.Where(p => p.Id == session.PatientId).Select(p => p.UserId).SingleAsync(ct);
        db.Notifications.Add(Notification.Create(patientUserId, NotificationKind.PhysioUpdated, PhysioRules.SessionReviewed));
        await db.SaveChangesAsync(ct);
        return await Project(db.PhysioSessions.Where(s => s.Id == session.Id)).SingleAsync(ct);
    }

    private IQueryable<PhysioSessionDto> Project(IQueryable<PhysioSession> list) =>
        from s in list
        join e in db.ExercisePrescriptions on s.ExercisePrescriptionId equals e.Id
        join x in db.Exercises on e.ExerciseId equals x.Id
        select new PhysioSessionDto(s.Id, s.PatientId, s.ExercisePrescriptionId, x.Key, s.Engine, s.CompletedAt, s.SetsDone, s.RepsDone,
            s.PainLevel, s.FormScore, s.Measurements.Count, s.ConfirmedAt, s.DoctorComment);
}
