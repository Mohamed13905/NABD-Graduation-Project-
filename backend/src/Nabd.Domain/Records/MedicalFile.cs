using Nabd.Domain.Doctors;

namespace Nabd.Domain.Records;

public enum MedicalFileKind { Lab, Radiology, Document, ChatAttachment }

/// <summary>Describes an uploaded file. The bytes are kept in file storage and served only after an access check.</summary>
public sealed class MedicalFile : TenantAggregate
{
    public const long MaxBytes = 10 * 1024 * 1024;

    private static readonly string[] AllowedTypes =
    [
        "image/jpeg", "image/png", "image/webp", "application/pdf",
        "audio/webm", "audio/ogg", "audio/mpeg", "audio/mp4", "video/mp4", "video/webm",
    ];

    private MedicalFile() { }

    public Guid PatientId { get; private set; }
    public Guid UploadedByUserId { get; private set; }

    /// <summary>The specialty asked to look at the file. Empty when the patient only stores it.</summary>
    public Guid? SpecialtyId { get; private set; }
    public MedicalFileKind Kind { get; private set; }
    public string FileName { get; private set; } = null!;
    public string ContentType { get; private set; } = null!;
    public long SizeBytes { get; private set; }

    /// <summary>Random storage name. Never built from the user's file name.</summary>
    public string StorageKey { get; private set; } = null!;
    public string? PatientNote { get; private set; }
    public string? DoctorComment { get; private set; }
    public Guid? ReviewedByDoctorId { get; private set; }
    public DateTime? ReviewedAt { get; private set; }

    public static Result<MedicalFile> Create(
        Guid patientId, Guid uploadedByUserId, Guid? specialtyId, MedicalFileKind kind,
        string fileName, string contentType, long sizeBytes, string? patientNote)
    {
        if (!AllowedTypes.Contains(contentType)) return Error.Validation("file.type", "This file type is not supported.");
        if (sizeBytes is <= 0 or > MaxBytes) return Error.Validation("file.size", "The file must be at most 10 MB.");
        var name = Text.Clean(Path.GetFileName(fileName.Replace('\\', '/'))) ?? "file";
        return new MedicalFile
        {
            PatientId = patientId,
            UploadedByUserId = uploadedByUserId,
            SpecialtyId = specialtyId,
            Kind = kind,
            // Keep the end, so that a long name does not lose its extension.
            FileName = name.Length > TextLength.Short ? name[^TextLength.Short..] : name,
            ContentType = contentType,
            SizeBytes = sizeBytes,
            StorageKey = Guid.NewGuid().ToString("N"),
            PatientNote = Text.Clean(patientNote),
        };
    }

    public Result Review(Doctor doctor, string comment, DateTime now)
    {
        if (!doctor.IsActive) return DoctorErrors.Inactive;
        if (SpecialtyId is not { } specialty || !doctor.PractisesIn(specialty)) return DoctorErrors.WrongSpecialty;
        if (Text.Clean(comment) is not { } clean) return Error.Validation("file.comment", "Write a comment for the patient.");
        (DoctorComment, ReviewedByDoctorId, ReviewedAt) = (clean, doctor.Id, now);
        return Result.Success();
    }
}
