using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using Nabd.Domain.Catalogue;
using Nabd.Domain.Common;
using Nabd.Domain.Doctors;
using Nabd.Domain.Identity;
using Nabd.Domain.Patients;
using Nabd.Domain.Tenants;

namespace Nabd.Infrastructure.Persistence.Configurations;

internal sealed class TenantConfiguration : IEntityTypeConfiguration<Tenant>
{
    public void Configure(EntityTypeBuilder<Tenant> b)
    {
        b.Property(x => x.Slug).HasMaxLength(TextLength.Key).IsUnicode(false);
        b.HasIndex(x => x.Slug).IsUnique();
        b.HasText(x => x.Name, TextLength.Short);
        b.ComplexProperty(x => x.Branding, c =>
        {
            c.IsRequired();
            c.Property(x => x.LogoUrl).HasMaxLength(TextLength.Medium);
            c.Property(x => x.PrimaryColor).HasMaxLength(7).IsUnicode(false);
            c.Property(x => x.SecondaryColor).HasMaxLength(7).IsUnicode(false);
            c.Property(x => x.Theme);
            c.Property(x => x.Language);
        });
        b.Property(x => x.TimeZoneId).HasMaxLength(TextLength.Key).IsUnicode(false);
        b.Property(x => x.PowerBiUrl).HasMaxLength(TextLength.Medium);
    }
}

internal sealed class BranchConfiguration : IEntityTypeConfiguration<Branch>
{
    public void Configure(EntityTypeBuilder<Branch> b)
    {
        b.HasText(x => x.Name, TextLength.Short);
        b.HasText(x => x.Address, TextLength.Medium);
    }
}

internal sealed class SpecialtyConfiguration : IEntityTypeConfiguration<Specialty>
{
    public void Configure(EntityTypeBuilder<Specialty> b)
    {
        b.ToTable(t => t.HasCheckConstraint("CK_Specialties_AiNeedsCollection", "[IsAiEnabled] = 0 OR [QdrantCollectionName] IS NOT NULL"));
        b.Property(x => x.Key).HasMaxLength(TextLength.Key).IsUnicode(false);
        b.HasIndex(x => new { x.TenantId, x.Key }).IsUnique();
        b.HasText(x => x.Name, TextLength.Short);
        b.HasText(x => x.Description, TextLength.Medium);
        b.Property(x => x.Icon).HasMaxLength(TextLength.Key);
        b.Property(x => x.QdrantCollectionName).HasMaxLength(TextLength.Key).IsUnicode(false);
        // Not per clinic: no two specialties anywhere may share a knowledge base.
        b.HasIndex(x => x.QdrantCollectionName).IsUnique();
        b.Property(x => x.RagConfigurationKey).HasMaxLength(TextLength.Key);
    }
}

internal sealed class UserConfiguration : IEntityTypeConfiguration<User>
{
    public void Configure(EntityTypeBuilder<User> b)
    {
        b.HasIndex(x => new { x.TenantId, x.Email }).IsUnique();
        b.HasText(x => x.DisplayName, TextLength.Short);
        b.Property(x => x.PasswordHash).HasMaxLength(TextLength.Medium);
    }
}

internal sealed class RefreshTokenConfiguration : IEntityTypeConfiguration<RefreshToken>
{
    public void Configure(EntityTypeBuilder<RefreshToken> b)
    {
        b.Property(x => x.TokenHash).HasMaxLength(128).IsUnicode(false);
        b.HasIndex(x => x.TokenHash).IsUnique();
        b.HasIndex(x => x.FamilyId);
        b.Property(x => x.RevokedAt).IsConcurrencyToken();
        b.BelongsTo<User>(nameof(RefreshToken.UserId));
    }
}

internal sealed class OtpCodeConfiguration : IEntityTypeConfiguration<OtpCode>
{
    public void Configure(EntityTypeBuilder<OtpCode> b)
    {
        b.Property(x => x.CodeHash).HasMaxLength(TextLength.Short).IsUnicode(false);
        b.HasIndex(x => new { x.TenantId, x.UserId, x.Purpose, x.SentAt });
        b.BelongsTo<User>(nameof(OtpCode.UserId));
    }
}

internal sealed class DoctorConfiguration : IEntityTypeConfiguration<Doctor>
{
    public void Configure(EntityTypeBuilder<Doctor> b)
    {
        b.HasText(x => x.Name, TextLength.Short);
        b.HasText(x => x.Title, TextLength.Short);
        b.HasText(x => x.Bio, TextLength.Long);
        b.HasMoney(x => x.ConsultationFee);
        b.HasIndex(x => new { x.TenantId, x.UserId }).IsUnique();
        b.BelongsTo<User>(nameof(Doctor.UserId));
        b.HasMany(x => x.Specialties).WithOne().HasForeignKey(x => x.DoctorId).OnDelete(DeleteBehavior.Cascade);
        b.HasMany(x => x.Schedules).WithOne().HasForeignKey(x => x.DoctorId).OnDelete(DeleteBehavior.Cascade);
    }
}

internal sealed class DoctorSpecialtyConfiguration : IEntityTypeConfiguration<DoctorSpecialty>
{
    public void Configure(EntityTypeBuilder<DoctorSpecialty> b)
    {
        b.ToTable("DoctorSpecialties");
        b.HasIndex(x => new { x.DoctorId, x.SpecialtyId }).IsUnique();
        b.BelongsTo<Specialty>(nameof(DoctorSpecialty.SpecialtyId));
    }
}

internal sealed class DoctorScheduleConfiguration : IEntityTypeConfiguration<DoctorSchedule>
{
    public void Configure(EntityTypeBuilder<DoctorSchedule> b)
    {
        b.ToTable("DoctorSchedules", t => t.HasCheckConstraint("CK_DoctorSchedules_Times", "[EndTime] > [StartTime]"));
        b.HasIndex(x => new { x.DoctorId, x.Day, x.StartTime }).IsUnique();
        b.BelongsTo<Branch>(nameof(DoctorSchedule.BranchId));
    }
}

internal sealed class PatientConfiguration : IEntityTypeConfiguration<Patient>
{
    public void Configure(EntityTypeBuilder<Patient> b)
    {
        b.HasText(x => x.Name, TextLength.Short);
        b.Property(x => x.Area).HasMaxLength(TextLength.Short);
        b.Property(x => x.BloodType).HasMaxLength(3).IsUnicode(false);
        b.HasIndex(x => new { x.TenantId, x.UserId }).IsUnique();
        b.BelongsTo<User>(nameof(Patient.UserId));
        b.OwnsOne(x => x.Insurance, i =>
        {
            i.Property(x => x.ProviderEn).HasMaxLength(TextLength.Short);
            i.Property(x => x.ProviderAr).HasMaxLength(TextLength.Short);
            i.Property(x => x.PolicyNumber).HasMaxLength(TextLength.Key);
        });
        b.HasMany(x => x.Conditions).WithOne().HasForeignKey(x => x.PatientId).OnDelete(DeleteBehavior.Cascade);
    }
}

internal sealed class PatientConditionConfiguration : IEntityTypeConfiguration<PatientCondition>
{
    public void Configure(EntityTypeBuilder<PatientCondition> b)
    {
        b.ToTable("PatientConditions");
        b.Property(x => x.Name).HasMaxLength(TextLength.Short);
        b.Property(x => x.Notes).HasMaxLength(TextLength.Medium);
        b.HasIndex(x => new { x.PatientId, x.Kind, x.Name }).IsUnique();
    }
}
