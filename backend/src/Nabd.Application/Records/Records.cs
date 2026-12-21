using FluentValidation;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Nabd.Application.Access;
using Nabd.Application.Conversations;
using Nabd.Domain.Common;
using Nabd.Domain.Doctors;
using Nabd.Domain.Engagement;
using Nabd.Domain.Patients;
using Nabd.Domain.Records;

namespace Nabd.Application.Records;

public sealed record MedicationDto(string Name, string Dosage, string Frequency, string? Duration, string? Instructions);
public sealed record OrderedTestDto(string Name, OrderedTestKind Kind);

public sealed record PrescriptionDto(
    Guid Id, Guid PatientId, Guid DoctorId, string DoctorNameEn, string DoctorNameAr, string SpecialtyKey, DateTime IssuedAt,
    string Diagnosis, string? Notes, IReadOnlyCollection<MedicationDto> Medications, IReadOnlyCollection<OrderedTestDto> Tests);

public sealed record DocumentDto(
    Guid Id, Guid PatientId, string FileName, string ContentType, long SizeBytes, MedicalFileKind Kind, string? SpecialtyKey,
    string? PatientNote, string? DoctorComment, DateTime? ReviewedAt, DateTime CreatedAt);

internal static class RecordErrors
{
    public static readonly Error PatientNotFound = Error.NotFound("patient.not_found", "Patient not found.");
    public static readonly Error DocumentNotFound = Error.NotFound("document.not_found", "Document not found.");
    public static readonly Error PatientRequired = Error.Validation("patient.required", "Choose a patient.");
}

/// <summary>Current prescriptions, newest first. Patients get their own; doctors name a patient they may see.</summary>
public sealed record ListPrescriptionsQuery(Guid? PatientId) : IRequest<Result<PrescriptionDto[]>>;

/// <summary>A doctor's prescription after a visit. It is shown to the patient at once.</summary>
public sealed record IssuePrescriptionCommand(
    Guid PatientId, string? SpecialtyKey, string Diagnosis, string? Notes,
    IReadOnlyCollection<MedicationInput>? Medications, IReadOnlyCollection<OrderedTestInput>? Tests) : IRequest<Result<PrescriptionDto>>;

public sealed class IssuePrescriptionValidator : AbstractValidator<IssuePrescriptionCommand>
{
    public IssuePrescriptionValidator()
    {
        RuleFor(x => x.Diagnosis).MaximumLength(TextLength.Long);
        RuleFor(x => x.Notes).MaximumLength(TextLength.Long);
        RuleFor(x => x.Medications).Must(m => m is null || m.Count <= 30).WithMessage("Use at most 30 medications.");
        RuleFor(x => x.Tests).Must(t => t is null || t.Count <= 30).WithMessage("Use at most 30 tests.");
        RuleForEach(x => x.Medications).Must(m => new[] { m.Name, m.Dosage, m.Frequency, m.Duration, m.Instructions }.All(v => v is null || v.Length <= TextLength.Short))
            .WithMessage("Keep each medication field short.");
        RuleForEach(x => x.Tests).Must(t => t.Name is null || t.Name.Length <= TextLength.Short).WithMessage("Keep each test name short.");
    }
}

public sealed class PrescriptionsHandler(INabdDb db, AccessRules access, ICurrentUser user, TimeProvider clock) :
    IRequestHandler<ListPrescriptionsQuery, Result<PrescriptionDto[]>>, IRequestHandler<IssuePrescriptionCommand, Result<PrescriptionDto>>
{
    public async Task<Result<PrescriptionDto[]>> Handle(ListPrescriptionsQuery q, CancellationToken ct)
    {
        var own = await access.OwnPatientIdAsync(ct);
        if (own is null && q.PatientId is null) return RecordErrors.PatientRequired;
        var patientId = own ?? q.PatientId!.Value;
        var list = (await access.PrescriptionsAsync(ct)).Where(p => p.PatientId == patientId && p.Status == PrescriptionStatus.Active);
        return await Project(list.OrderByDescending(p => p.IssuedAt)).ToArrayAsync(ct);
    }

    public async Task<Result<PrescriptionDto>> Handle(IssuePrescriptionCommand c, CancellationToken ct)
    {
        var doctor = await db.Doctors.Include(d => d.Specialties).SingleOrDefaultAsync(d => d.UserId == user.UserId && d.IsActive, ct);
        if (doctor is null) return DoctorErrors.Inactive;
        var patient = await (await access.PatientsAsync(ct)).Where(p => p.Id == c.PatientId).Select(p => new { p.Id, p.UserId }).FirstOrDefaultAsync(ct);
        if (patient is null) return RecordErrors.PatientNotFound;

        var specialtyId = await SpecialtyAsync(doctor, c.SpecialtyKey, ct);
        if (specialtyId is null) return Error.Validation("prescription.specialty", "Choose one of your specialties.");
        var issued = Prescription.Issue(patient.Id, doctor, specialtyId.Value, null, c.Diagnosis, c.Notes,
            c.Medications ?? [], c.Tests ?? [], clock.GetUtcNow().UtcDateTime);
        if (issued.IsFailure) return issued.Error;

        db.Prescriptions.Add(issued.Value);
        db.Notifications.Add(Notification.Create(patient.UserId, NotificationKind.RecordUpdated, RecordTexts.Prescription));
        await db.SaveChangesAsync(ct);
        return await Project(db.Prescriptions.Where(p => p.Id == issued.Value.Id)).SingleAsync(ct);
    }

    /// <summary>The named specialty, or the doctor's only one.</summary>
    private async Task<Guid?> SpecialtyAsync(Doctor doctor, string? key, CancellationToken ct)
    {
        var ids = doctor.Specialties.Select(s => s.SpecialtyId).ToList();
        if (string.IsNullOrWhiteSpace(key)) return ids.Count == 1 ? ids[0] : null;
        return await db.Specialties.Where(s => s.Key == key && ids.Contains(s.Id)).Select(s => (Guid?)s.Id).FirstOrDefaultAsync(ct);
    }

    private IQueryable<PrescriptionDto> Project(IQueryable<Prescription> list) =>
        from p in list
        join d in db.Doctors on p.DoctorId equals d.Id
        join s in db.Specialties on p.SpecialtyId equals s.Id
        select new PrescriptionDto(
            p.Id, p.PatientId, p.DoctorId, d.Name.En, d.Name.Ar, s.Key, p.IssuedAt, p.Diagnosis, p.Notes,
            p.Items.OrderBy(i => i.Position).Select(i => new MedicationDto(i.Name, i.Dosage, i.Frequency, i.Duration, i.Instructions)).ToList(),
            p.Tests.Select(t => new OrderedTestDto(t.Name, t.Kind)).ToList());
}

/// <summary>Uploaded lab results, scans and other documents, newest first. Doctors name a patient.</summary>
public sealed record ListDocumentsQuery(Guid? PatientId) : IRequest<Result<DocumentDto[]>>;

/// <summary>
/// A patient's own upload. Without a specialty only the patient sees it. With one, that specialty's doctors may open it and comment.
/// The stream must support seeking, as uploaded form files do.
/// </summary>
public sealed record UploadDocumentCommand(MedicalFileKind Kind, string? SpecialtyKey, string? Note, string FileName, string ContentType, Stream Content)
    : IRequest<Result<DocumentDto>>;

public sealed record ReviewDocumentCommand(Guid Id, string Comment) : IRequest<Result<DocumentDto>>;

public sealed class DocumentsHandler(INabdDb db, AccessRules access, ICurrentUser user, IFileStorage storage, TimeProvider clock) :
    IRequestHandler<ListDocumentsQuery, Result<DocumentDto[]>>, IRequestHandler<UploadDocumentCommand, Result<DocumentDto>>,
    IRequestHandler<ReviewDocumentCommand, Result<DocumentDto>>
{
    /// <summary>Images and PDF files only. Voice notes and videos belong in the AI chat.</summary>
    private static readonly string[] DocumentTypes = ["image/jpeg", "image/png", "image/webp", "application/pdf"];

    public async Task<Result<DocumentDto[]>> Handle(ListDocumentsQuery q, CancellationToken ct)
    {
        var own = await access.OwnPatientIdAsync(ct);
        if (own is null && q.PatientId is null) return RecordErrors.PatientRequired;
        var patientId = own ?? q.PatientId!.Value;
        var files = (await access.MedicalFilesAsync(ct)).Where(f => f.PatientId == patientId && f.Kind != MedicalFileKind.ChatAttachment);
        return await Project(files.OrderByDescending(f => f.CreatedAt)).ToArrayAsync(ct);
    }

    public async Task<Result<DocumentDto>> Handle(UploadDocumentCommand c, CancellationToken ct)
    {
        if (c.Kind == MedicalFileKind.ChatAttachment) return Error.Validation("document.kind", "Choose lab, radiology or document.");
        if (c.Note is { Length: > TextLength.Long }) return Error.Validation("document.note", "The note is too long.");
        var patientId = (await access.OwnPatientIdAsync(ct))!.Value;
        Guid? specialtyId = null;
        if (!string.IsNullOrWhiteSpace(c.SpecialtyKey))
        {
            specialtyId = await db.Specialties.Where(s => s.Key == c.SpecialtyKey && s.IsActive).Select(s => (Guid?)s.Id).FirstOrDefaultAsync(ct);
            if (specialtyId is null) return Error.Validation("document.specialty", "Choose an available specialty.");
        }

        // Browsers add details such as "image/png;charset=binary".
        var type = c.ContentType.Split(';')[0].Trim().ToLowerInvariant();
        if (!DocumentTypes.Contains(type)) return Error.Validation("file.type", "Upload an image or a PDF file.");
        var created = MedicalFile.Create(patientId, user.UserId, specialtyId, c.Kind, c.FileName, type, c.Content.Length, c.Note);
        if (created.IsFailure) return created.Error;
        var start = new byte[FileSignature.Length];
        var read = await c.Content.ReadAtLeastAsync(start, start.Length, throwOnEndOfStream: false, ct);
        if (!FileSignature.Matches(type, start.AsSpan(0, read))) return Error.Validation("file.type", "This file is not what its type says.");

        var file = created.Value;
        c.Content.Position = 0;
        await storage.SaveAsync(file.StorageKey, c.Content, ct);
        try
        {
            db.MedicalFiles.Add(file);
            await db.SaveChangesAsync(ct);
        }
        catch
        {
            await storage.DeleteAsync(file.StorageKey);
            throw;
        }

        return await Project(db.MedicalFiles.Where(f => f.Id == file.Id)).SingleAsync(ct);
    }

    public async Task<Result<DocumentDto>> Handle(ReviewDocumentCommand c, CancellationToken ct)
    {
        var doctor = await db.Doctors.Include(d => d.Specialties).SingleOrDefaultAsync(d => d.UserId == user.UserId && d.IsActive, ct);
        if (doctor is null) return DoctorErrors.Inactive;
        var visible = (await access.MedicalFilesAsync(ct)).Where(f => f.Id == c.Id && f.Kind != MedicalFileKind.ChatAttachment).Select(f => f.Id);
        var file = await db.MedicalFiles.FirstOrDefaultAsync(f => visible.Contains(f.Id), ct);
        if (file is null) return RecordErrors.DocumentNotFound;

        var reviewed = file.Review(doctor, c.Comment, clock.GetUtcNow().UtcDateTime);
        if (reviewed.IsFailure) return reviewed.Error;
        var patientUserId = await db.Patients.Where(p => p.Id == file.PatientId).Select(p => p.UserId).SingleAsync(ct);
        db.Notifications.Add(Notification.Create(patientUserId, NotificationKind.RecordUpdated, RecordTexts.DocumentReviewed));
        await db.SaveChangesAsync(ct);
        return await Project(db.MedicalFiles.Where(f => f.Id == file.Id)).SingleAsync(ct);
    }

    private IQueryable<DocumentDto> Project(IQueryable<MedicalFile> files) =>
        from f in files
        from s in db.Specialties.Where(s => s.Id == f.SpecialtyId).DefaultIfEmpty()
        select new DocumentDto(f.Id, f.PatientId, f.FileName, f.ContentType, f.SizeBytes, f.Kind, s == null ? null : s.Key,
            f.PatientNote, f.DoctorComment, f.ReviewedAt, f.CreatedAt);
}

/// <summary>Only the clinic sets a patient's insurance. Patients can read it in their profile.</summary>
public sealed record SetInsuranceCommand(Guid PatientId, InsuranceDto? Insurance) : IRequest<Result<PatientDto>>;

public sealed class SetInsuranceValidator : AbstractValidator<SetInsuranceCommand>
{
    public SetInsuranceValidator()
    {
        When(x => x.Insurance is not null, () =>
        {
            this.RequireText("provider", x => x.Insurance!.ProviderEn, x => x.Insurance!.ProviderAr, TextLength.Short);
            RuleFor(x => x.Insurance!.PolicyNumber).MaximumLength(TextLength.Short);
        });
    }
}

public sealed class SetInsuranceHandler(INabdDb db) : IRequestHandler<SetInsuranceCommand, Result<PatientDto>>
{
    public async Task<Result<PatientDto>> Handle(SetInsuranceCommand c, CancellationToken ct)
    {
        var patient = await db.Patients.Include(p => p.Conditions).FirstOrDefaultAsync(p => p.Id == c.PatientId, ct);
        if (patient is null) return RecordErrors.PatientNotFound;
        if (c.Insurance is not { } i) patient.SetInsurance(null);
        else
        {
            var policy = InsurancePolicy.Create(ValidationRules.Text(i.ProviderEn, i.ProviderAr), i.PolicyNumber, i.CoveragePercent, i.ValidUntil);
            if (policy.IsFailure) return policy.Error;
            patient.SetInsurance(policy.Value);
        }

        await db.SaveChangesAsync(ct);
        return PatientDto.From(patient);
    }
}

/// <summary>Fixed wording, so a notification never carries medical details.</summary>
internal static class RecordTexts
{
    public static readonly LocalizedText Prescription = LocalizedText.Create(
        "Your doctor sent you a prescription. You can find it in your medical history.",
        "أرسل لك طبيبك روشتة. تجدها في سجلك الطبي.").Value;

    public static readonly LocalizedText DocumentReviewed = LocalizedText.Create(
        "A doctor commented on a file you uploaded. You can read it in your medical history.",
        "علّق طبيب على ملف رفعته. يمكنك قراءة التعليق في سجلك الطبي.").Value;
}
