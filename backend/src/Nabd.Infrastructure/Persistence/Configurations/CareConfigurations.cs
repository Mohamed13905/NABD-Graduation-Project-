using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using Nabd.Domain.Appointments;
using Nabd.Domain.Catalogue;
using Nabd.Domain.Common;
using Nabd.Domain.Conversations;
using Nabd.Domain.Doctors;
using Nabd.Domain.Identity;
using Nabd.Domain.Patients;
using Nabd.Domain.Payments;
using Nabd.Domain.Physiotherapy;
using Nabd.Domain.Records;
using Nabd.Domain.Tenants;

namespace Nabd.Infrastructure.Persistence.Configurations;

internal sealed class AppointmentConfiguration : IEntityTypeConfiguration<Appointment>
{
    /// <summary>Bookings that still take up the doctor's time.</summary>
    private const string Live = "[Status] IN ('held', 'confirmed')";

    public void Configure(EntityTypeBuilder<Appointment> b)
    {
        b.ToTable(t => t.HasCheckConstraint("CK_Appointments_Times", "[EndsAt] > [StartsAt]"));
        b.HasMoney(x => x.Fee);
        b.Property(x => x.CancellationReason).HasMaxLength(TextLength.Medium);

        // The last line of defence against double booking, for the doctor and for the patient.
        b.HasIndex(x => new { x.DoctorId, x.StartsAt }, "UX_Appointments_Doctor_Live").IsUnique().HasFilter(Live);
        b.HasIndex(x => new { x.PatientId, x.StartsAt }, "UX_Appointments_Patient_Live").IsUnique().HasFilter(Live);
        b.HasIndex(x => x.HoldExpiresAt).HasFilter("[Status] = 'held'");
        b.HasIndex(x => new { x.TenantId, x.StartsAt });

        b.BelongsTo<Patient>(nameof(Appointment.PatientId));
        b.BelongsTo<Doctor>(nameof(Appointment.DoctorId));
        b.BelongsTo<Specialty>(nameof(Appointment.SpecialtyId));
        b.BelongsTo<Branch>(nameof(Appointment.BranchId));
        b.BelongsTo<Conversation>(nameof(Appointment.ConversationId));
    }
}

internal sealed class QueueTicketConfiguration : IEntityTypeConfiguration<QueueTicket>
{
    public void Configure(EntityTypeBuilder<QueueTicket> b)
    {
        b.HasIndex(x => new { x.DoctorId, x.Day, x.Number }).IsUnique();
        b.HasIndex(x => new { x.TenantId, x.AppointmentId, x.Day }).IsUnique();
        b.HasIndex(x => new { x.DoctorId, x.Day }, "UX_QueueTickets_InConsultation").IsUnique().HasFilter("[Status] = 'in_consultation'");
        b.BelongsTo<Appointment>(nameof(QueueTicket.AppointmentId));
        b.BelongsTo<Doctor>(nameof(QueueTicket.DoctorId));
        b.BelongsTo<Patient>(nameof(QueueTicket.PatientId));
        b.BelongsTo<Branch>(nameof(QueueTicket.BranchId));
    }
}

internal sealed class PaymentConfiguration : IEntityTypeConfiguration<Payment>
{
    public void Configure(EntityTypeBuilder<Payment> b)
    {
        b.HasMoney(x => x.Amount);
        b.Property(x => x.MerchantReference).HasMaxLength(TextLength.Key).IsUnicode(false);
        b.HasIndex(x => x.MerchantReference).IsUnique();
        b.Property(x => x.ProviderIntentionId).HasMaxLength(TextLength.Short).IsUnicode(false);
        b.Property(x => x.ProviderOrderId).HasMaxLength(TextLength.Short).IsUnicode(false);
        b.HasIndex(x => x.ProviderOrderId).IsUnique();
        b.Property(x => x.ProviderTransactionId).HasMaxLength(TextLength.Short).IsUnicode(false);
        b.HasIndex(x => x.ProviderTransactionId).IsUnique();
        b.Property(x => x.FailureReason).HasMaxLength(TextLength.Medium);
        b.BelongsTo<Appointment>(nameof(Payment.AppointmentId));
        b.BelongsTo<Patient>(nameof(Payment.PatientId));
    }
}

internal sealed class ProcessedWebhookConfiguration : IEntityTypeConfiguration<ProcessedWebhook>
{
    public void Configure(EntityTypeBuilder<ProcessedWebhook> b)
    {
        b.Property(x => x.IdempotencyKey).HasMaxLength(TextLength.Short);
        b.HasIndex(x => new { x.Provider, x.IdempotencyKey }).IsUnique();
    }
}

internal sealed class MedicalRecordConfiguration : IEntityTypeConfiguration<MedicalRecord>
{
    public void Configure(EntityTypeBuilder<MedicalRecord> b)
    {
        b.Property(x => x.Diagnosis).HasMaxLength(TextLength.Medium);
        b.Property(x => x.Notes).HasMaxLength(TextLength.Long);
        b.HasIndex(x => new { x.TenantId, x.PatientId, x.VisitDate });
        b.BelongsTo<Patient>(nameof(MedicalRecord.PatientId));
        b.BelongsTo<Doctor>(nameof(MedicalRecord.DoctorId));
        b.BelongsTo<Specialty>(nameof(MedicalRecord.SpecialtyId));
        b.BelongsTo<Appointment>(nameof(MedicalRecord.AppointmentId));
    }
}

internal sealed class PrescriptionConfiguration : IEntityTypeConfiguration<Prescription>
{
    public void Configure(EntityTypeBuilder<Prescription> b)
    {
        b.Property(x => x.Diagnosis).HasMaxLength(TextLength.Medium);
        b.Property(x => x.Notes).HasMaxLength(TextLength.Long);
        b.Property(x => x.RevisionReason).HasMaxLength(TextLength.Medium);
        b.Property(x => x.CancellationReason).HasMaxLength(TextLength.Medium);
        b.HasIndex(x => new { x.SeriesId, x.Version }).IsUnique();
        b.HasIndex(x => new { x.TenantId, x.PatientId, x.IssuedAt });
        b.BelongsTo<Patient>(nameof(Prescription.PatientId));
        b.BelongsTo<Doctor>(nameof(Prescription.DoctorId));
        b.BelongsTo<Specialty>(nameof(Prescription.SpecialtyId));
        b.BelongsTo<MedicalRecord>(nameof(Prescription.MedicalRecordId));
        b.HasMany(x => x.Items).WithOne().HasForeignKey(x => x.PrescriptionId).OnDelete(DeleteBehavior.Cascade);
        b.HasMany(x => x.Tests).WithOne().HasForeignKey(x => x.PrescriptionId).OnDelete(DeleteBehavior.Cascade);
    }
}

internal sealed class PrescriptionItemConfiguration : IEntityTypeConfiguration<PrescriptionItem>
{
    public void Configure(EntityTypeBuilder<PrescriptionItem> b)
    {
        b.ToTable("PrescriptionItems");
        b.Property(x => x.Name).HasMaxLength(TextLength.Short);
        b.Property(x => x.Dosage).HasMaxLength(TextLength.Short);
        b.Property(x => x.Frequency).HasMaxLength(TextLength.Short);
        b.Property(x => x.Duration).HasMaxLength(TextLength.Short);
        b.Property(x => x.Instructions).HasMaxLength(TextLength.Medium);
    }
}

internal sealed class OrderedTestConfiguration : IEntityTypeConfiguration<OrderedTest>
{
    public void Configure(EntityTypeBuilder<OrderedTest> b)
    {
        b.ToTable("OrderedTests");
        b.Property(x => x.Name).HasMaxLength(TextLength.Short);
    }
}

internal sealed class MedicalFileConfiguration : IEntityTypeConfiguration<MedicalFile>
{
    public void Configure(EntityTypeBuilder<MedicalFile> b)
    {
        b.Property(x => x.FileName).HasMaxLength(TextLength.Short);
        b.Property(x => x.ContentType).HasMaxLength(TextLength.Key).IsUnicode(false);
        b.Property(x => x.StorageKey).HasMaxLength(TextLength.Key).IsUnicode(false);
        b.HasIndex(x => x.StorageKey).IsUnique();
        b.Property(x => x.PatientNote).HasMaxLength(TextLength.Medium);
        b.Property(x => x.DoctorComment).HasMaxLength(TextLength.Long);
        b.HasIndex(x => new { x.TenantId, x.PatientId, x.CreatedAt });
        b.BelongsTo<Patient>(nameof(MedicalFile.PatientId));
        b.BelongsTo<User>(nameof(MedicalFile.UploadedByUserId));
        b.BelongsTo<Specialty>(nameof(MedicalFile.SpecialtyId));
        b.BelongsTo<Doctor>(nameof(MedicalFile.ReviewedByDoctorId));
    }
}

internal sealed class ExerciseConfiguration : IEntityTypeConfiguration<Exercise>
{
    public void Configure(EntityTypeBuilder<Exercise> b)
    {
        b.Property(x => x.Key).HasMaxLength(TextLength.Key).IsUnicode(false);
        b.HasIndex(x => new { x.TenantId, x.Key }).IsUnique();
        b.HasText(x => x.Name, TextLength.Short);
        b.HasText(x => x.Instructions, TextLength.Medium);
        b.Property(x => x.TrackedJoint).HasMaxLength(TextLength.Key).IsUnicode(false);
    }
}

internal sealed class ExercisePrescriptionConfiguration : IEntityTypeConfiguration<ExercisePrescription>
{
    public void Configure(EntityTypeBuilder<ExercisePrescription> b)
    {
        b.HasIndex(x => new { x.TenantId, x.PatientId, x.IsActive });
        b.BelongsTo<Patient>(nameof(ExercisePrescription.PatientId));
        b.BelongsTo<Doctor>(nameof(ExercisePrescription.DoctorId));
        b.BelongsTo<Specialty>(nameof(ExercisePrescription.SpecialtyId));
        b.BelongsTo<Exercise>(nameof(ExercisePrescription.ExerciseId));
    }
}

internal sealed class PhysioSessionConfiguration : IEntityTypeConfiguration<PhysioSession>
{
    public void Configure(EntityTypeBuilder<PhysioSession> b)
    {
        b.Property(x => x.DoctorComment).HasMaxLength(TextLength.Medium);
        b.HasIndex(x => new { x.TenantId, x.PatientId, x.CompletedAt });
        b.BelongsTo<Patient>(nameof(PhysioSession.PatientId));
        b.BelongsTo<ExercisePrescription>(nameof(PhysioSession.ExercisePrescriptionId));
        b.BelongsTo<Specialty>(nameof(PhysioSession.SpecialtyId));
        b.BelongsTo<Doctor>(nameof(PhysioSession.ConfirmedByDoctorId));
        b.HasMany(x => x.Measurements).WithOne().HasForeignKey(x => x.PhysioSessionId).OnDelete(DeleteBehavior.Cascade);
    }
}

internal sealed class RepMeasurementConfiguration : IEntityTypeConfiguration<RepMeasurement>
{
    public void Configure(EntityTypeBuilder<RepMeasurement> b)
    {
        b.ToTable("RepMeasurements");
        b.Property(x => x.Joint).HasMaxLength(TextLength.Key).IsUnicode(false);
        b.Property(x => x.Feedback).HasMaxLength(TextLength.Short);
    }
}
