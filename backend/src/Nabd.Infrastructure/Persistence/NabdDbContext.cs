using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;
using Nabd.Application;
using Nabd.Domain.Appointments;
using Nabd.Domain.Catalogue;
using Nabd.Domain.Common;
using Nabd.Domain.Conversations;
using Nabd.Domain.Doctors;
using Nabd.Domain.Engagement;
using Nabd.Domain.Identity;
using Nabd.Domain.Patients;
using Nabd.Domain.Payments;
using Nabd.Domain.Physiotherapy;
using Nabd.Domain.Records;
using Nabd.Domain.Tenants;

namespace Nabd.Infrastructure.Persistence;

/// <summary>
/// Every tenant-scoped query is limited to the current clinic, and every write is checked against it.
/// With no clinic set, queries return nothing and writes fail.
/// </summary>
public sealed class NabdDbContext(
    DbContextOptions<NabdDbContext> options, ITenantContext tenant, TimeProvider clock, IDomainEventDispatcher events)
    : DbContext(options), INabdDb
{
    public DbSet<Tenant> Tenants => Set<Tenant>();
    public DbSet<ProcessedWebhook> ProcessedWebhooks => Set<ProcessedWebhook>();
    public DbSet<Branch> Branches => Set<Branch>();
    public DbSet<Specialty> Specialties => Set<Specialty>();
    public DbSet<User> Users => Set<User>();
    public DbSet<RefreshToken> RefreshTokens => Set<RefreshToken>();
    public DbSet<OtpCode> OtpCodes => Set<OtpCode>();
    public DbSet<Doctor> Doctors => Set<Doctor>();
    public DbSet<Patient> Patients => Set<Patient>();
    public DbSet<MedicalRecord> MedicalRecords => Set<MedicalRecord>();
    public DbSet<Prescription> Prescriptions => Set<Prescription>();
    public DbSet<MedicalFile> MedicalFiles => Set<MedicalFile>();
    public DbSet<Appointment> Appointments => Set<Appointment>();
    public DbSet<QueueTicket> QueueTickets => Set<QueueTicket>();
    public DbSet<Payment> Payments => Set<Payment>();
    public DbSet<Conversation> Conversations => Set<Conversation>();
    public DbSet<Exercise> Exercises => Set<Exercise>();
    public DbSet<ExercisePrescription> ExercisePrescriptions => Set<ExercisePrescription>();
    public DbSet<PhysioSession> PhysioSessions => Set<PhysioSession>();
    public DbSet<Notification> Notifications => Set<Notification>();
    public DbSet<DirectMessage> DirectMessages => Set<DirectMessage>();
    public DbSet<Article> Articles => Set<Article>();

    private Guid? CurrentTenantId => tenant.TenantId;

    protected override void ConfigureConventions(ModelConfigurationBuilder builder) => ModelConventions.Configure(builder);

    protected override void OnModelCreating(ModelBuilder builder)
    {
        builder.Ignore<IDomainEvent>();
        builder.ApplyConfigurationsFromAssembly(typeof(NabdDbContext).Assembly);
        ModelConventions.ApplyToEntities(builder);

        var addFilter = typeof(NabdDbContext).GetMethod(nameof(AddTenantFilter), System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance)!;
        foreach (var type in builder.Model.GetEntityTypes().Select(t => t.ClrType).Where(t => t.IsAssignableTo(typeof(ITenantScoped))).ToList())
            addFilter.MakeGenericMethod(type).Invoke(this, [builder]);
    }

    private void AddTenantFilter<TEntity>(ModelBuilder builder) where TEntity : class, ITenantScoped =>
        builder.Entity<TEntity>().HasQueryFilter(e => e.TenantId == CurrentTenantId);

    /// <summary>
    /// Events are sent after the save, for things like live updates and alerts. Changes that must succeed or fail together
    /// belong in the same save, not in an event handler.
    /// </summary>
    public override async Task<int> SaveChangesAsync(bool acceptAllChangesOnSuccess, CancellationToken ct = default)
    {
        PrepareChanges();
        var changed = ChangeTracker.Entries<AggregateRoot>().Select(e => e.Entity).Where(e => e.DomainEvents.Count > 0).ToList();
        var count = await base.SaveChangesAsync(acceptAllChangesOnSuccess, ct);

        var raised = changed.SelectMany(e => e.DomainEvents).ToList();
        changed.ForEach(e => e.ClearDomainEvents());
        if (raised.Count > 0) await events.DispatchAsync(raised, ct);
        return count;
    }

    public bool LostRace(DbUpdateException e) => e.InnerException is SqlException { Number: 2601 or 2627 or 1205 };

    public override int SaveChanges(bool acceptAllChangesOnSuccess) =>
        throw new NotSupportedException("Use SaveChangesAsync, so that domain events are sent.");

    private void PrepareChanges()
    {
        var now = clock.GetUtcNow().UtcDateTime;
        foreach (var entry in ChangeTracker.Entries().ToList())
        {
            if (entry.State is EntityState.Unchanged or EntityState.Detached) continue;

            if (entry.Entity is ITenantScoped scoped)
            {
                var current = CurrentTenantId ?? throw new InvalidOperationException("No clinic is set, so tenant data cannot be saved.");
                if (entry.State == EntityState.Added && scoped.TenantId == Guid.Empty)
                    entry.Property(nameof(ITenantScoped.TenantId)).CurrentValue = current;
                else if (scoped.TenantId != current)
                    throw new InvalidOperationException("This record belongs to another clinic.");
            }

            if (entry.Entity is not Entity) continue;
            if (entry.State == EntityState.Added) entry.Property(nameof(Entity.CreatedAt)).CurrentValue = now;
            if (entry.State == EntityState.Modified) entry.Property(nameof(Entity.UpdatedAt)).CurrentValue = now;
        }
    }
}
