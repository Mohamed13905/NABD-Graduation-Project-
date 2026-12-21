using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using Nabd.Domain.Appointments;
using Nabd.Domain.Catalogue;
using Nabd.Domain.Common;
using Nabd.Domain.Conversations;
using Nabd.Domain.Doctors;
using Nabd.Domain.Engagement;
using Nabd.Domain.Identity;
using Nabd.Domain.Patients;
using Nabd.Domain.Records;

namespace Nabd.Infrastructure.Persistence.Configurations;

internal sealed class ConversationConfiguration : IEntityTypeConfiguration<Conversation>
{
    public void Configure(EntityTypeBuilder<Conversation> b)
    {
        b.ToTable(t => t.HasCheckConstraint("CK_Conversations_Status",
            "[Status] IN ('in_progress', 'pending_doctor_review', 'confirmed', 'edited', 'appointment_required', 'appointment_pending', 'appointment_confirmed')"));
        b.Property(x => x.SpecialtyKey).HasMaxLength(TextLength.Key).IsUnicode(false);
        b.HasText(x => x.SpecialtyName, TextLength.Short);
        b.Property(x => x.QdrantCollectionName).HasMaxLength(TextLength.Key).IsUnicode(false);
        b.Property(x => x.RagConfigurationKey).HasMaxLength(TextLength.Key);

        b.HasIndex(x => new { x.TenantId, x.PatientId, x.LastActivityAt });
        b.HasIndex(x => new { x.TenantId, x.SpecialtyId, x.Status, x.EndedAt });
        b.HasIndex(x => x.EmergencyRaisedAt).HasFilter("[EmergencyRaisedAt] IS NOT NULL AND [EmergencyAcknowledgedAt] IS NULL");

        b.BelongsTo<Patient>(nameof(Conversation.PatientId));
        b.BelongsTo<Specialty>(nameof(Conversation.SpecialtyId));
        b.BelongsTo<User>(nameof(Conversation.EmergencyAcknowledgedByUserId));
        b.BelongsTo<Appointment>(nameof(Conversation.AppointmentId));
        b.HasMany(x => x.Messages).WithOne().HasForeignKey(x => x.ConversationId).OnDelete(DeleteBehavior.Restrict);
        b.HasOne(x => x.Review).WithOne().HasForeignKey<ConversationReview>(x => x.ConversationId).OnDelete(DeleteBehavior.Restrict);
    }
}

internal sealed class ConversationMessageConfiguration : IEntityTypeConfiguration<ConversationMessage>
{
    public void Configure(EntityTypeBuilder<ConversationMessage> b)
    {
        b.ToTable("ConversationMessages");
        // No length limit: a long AI reply must never be lost. Patient messages are limited by the domain.
        b.HasIndex(x => new { x.ConversationId, x.Sequence }).IsUnique();
        b.HasIndex(x => new { x.ConversationId, x.ClientMessageId }).IsUnique().HasFilter("[ClientMessageId] IS NOT NULL");
        b.HasIndex(x => new { x.ConversationId, x.InReplyToId }).IsUnique().HasFilter("[InReplyToId] IS NOT NULL");
        b.OwnsMany(x => x.Sources, s => s.ToJson());
        b.BelongsTo<MedicalFile>(nameof(ConversationMessage.MedicalFileId));
    }
}

internal sealed class ConversationReviewConfiguration : IEntityTypeConfiguration<ConversationReview>
{
    public void Configure(EntityTypeBuilder<ConversationReview> b)
    {
        b.ToTable("ConversationReviews");
        b.Property(x => x.DecisionReason).HasMaxLength(TextLength.Long);
        b.BelongsTo<Doctor>(nameof(ConversationReview.AssignedDoctorId));
        b.BelongsTo<Doctor>(nameof(ConversationReview.ReviewedByDoctorId));
    }
}

internal sealed class NotificationConfiguration : IEntityTypeConfiguration<Notification>
{
    public void Configure(EntityTypeBuilder<Notification> b)
    {
        b.HasText(x => x.Body, TextLength.Medium);
        b.HasIndex(x => new { x.TenantId, x.UserId, x.ReadAt, x.CreatedAt });
        b.BelongsTo<User>(nameof(Notification.UserId));
        b.BelongsTo<Conversation>(nameof(Notification.ConversationId));
        b.BelongsTo<Appointment>(nameof(Notification.AppointmentId));
    }
}

internal sealed class DirectMessageConfiguration : IEntityTypeConfiguration<DirectMessage>
{
    public void Configure(EntityTypeBuilder<DirectMessage> b)
    {
        b.Property(x => x.Content).HasMaxLength(TextLength.Long);
        b.HasIndex(x => new { x.TenantId, x.PatientId, x.DoctorId, x.SentAt });
        b.BelongsTo<Patient>(nameof(DirectMessage.PatientId));
        b.BelongsTo<Doctor>(nameof(DirectMessage.DoctorId));
        b.BelongsTo<MedicalFile>(nameof(DirectMessage.MedicalFileId));
    }
}

internal sealed class ArticleConfiguration : IEntityTypeConfiguration<Article>
{
    public void Configure(EntityTypeBuilder<Article> b)
    {
        b.HasText(x => x.Title, TextLength.Short);
        b.ComplexProperty(x => x.Body, t =>
        {
            t.IsRequired();
            t.Property(x => x.En);
            t.Property(x => x.Ar);
        });
        b.Property(x => x.CoverKey).HasMaxLength(32).IsUnicode(false);
        b.Property(x => x.CoverContentType).HasMaxLength(32).IsUnicode(false);
        b.HasIndex(x => new { x.TenantId, x.PublishedAt });
        b.BelongsTo<Doctor>(nameof(Article.AuthorDoctorId));
        b.BelongsTo<Specialty>(nameof(Article.SpecialtyId));
    }
}
