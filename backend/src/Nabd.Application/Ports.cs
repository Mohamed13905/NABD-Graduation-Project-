using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.ChangeTracking;
using Microsoft.Extensions.DependencyInjection;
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

namespace Nabd.Application;

/// <summary>The database as handlers see it. Queries and saves are limited to the current clinic.</summary>
public interface INabdDb
{
    DbSet<Tenant> Tenants { get; }
    DbSet<Branch> Branches { get; }
    DbSet<Specialty> Specialties { get; }
    DbSet<User> Users { get; }
    DbSet<RefreshToken> RefreshTokens { get; }
    DbSet<OtpCode> OtpCodes { get; }
    DbSet<Doctor> Doctors { get; }
    DbSet<Patient> Patients { get; }
    DbSet<Appointment> Appointments { get; }
    DbSet<QueueTicket> QueueTickets { get; }
    DbSet<Payment> Payments { get; }
    DbSet<ProcessedWebhook> ProcessedWebhooks { get; }
    DbSet<Notification> Notifications { get; }
    DbSet<Conversation> Conversations { get; }
    DbSet<MedicalRecord> MedicalRecords { get; }
    DbSet<Prescription> Prescriptions { get; }
    DbSet<MedicalFile> MedicalFiles { get; }
    DbSet<Exercise> Exercises { get; }
    DbSet<ExercisePrescription> ExercisePrescriptions { get; }
    DbSet<PhysioSession> PhysioSessions { get; }
    DbSet<DirectMessage> DirectMessages { get; }
    DbSet<Article> Articles { get; }
    ChangeTracker ChangeTracker { get; }

    /// <summary>True when the save lost a race: someone else inserted the same key first, or the database stopped one of two blocked saves.</summary>
    bool LostRace(DbUpdateException e);
    Task<int> SaveChangesAsync(CancellationToken ct = default);
}

/// <summary>Who is calling. Every value comes from the verified access token.</summary>
public interface ICurrentUser
{
    bool IsSignedIn { get; }
    Guid UserId { get; }
    UserRole Role { get; }
}

public interface IPasswordService
{
    string Hash(string password);

    /// <summary>With no stored hash it takes as long as a real check, so timing does not show whether an account exists.</summary>
    bool Verify(string? hash, string password);
}

public sealed record AccessToken(string Value, DateTime ExpiresAt);
public sealed record NewRefreshToken(string Value, string Hash, DateTime ExpiresAt);

public interface ITokenService
{
    AccessToken CreateAccessToken(User user);
    NewRefreshToken CreateRefreshToken();
    string HashRefreshToken(string value);

    /// <summary>A random six-digit code.</summary>
    string CreateOtp();

    /// <summary>Keyed, because six digits alone are easy to guess from a plain hash.</summary>
    string HashOtp(Guid userId, OtpPurpose purpose, string code);
}

public sealed record EmailMessage(string To, string Subject, string Body, string? HtmlBody = null);

/// <summary>Sends in the background, so response times do not show whether an account exists.</summary>
public interface IEmailQueue
{
    void Enqueue(EmailMessage message);
}

/// <summary>Runs work for another clinic in its own scope. Only for platform administration and background jobs.</summary>
public sealed class TenantRunner(IServiceScopeFactory scopes)
{
    public async Task<T> RunAsync<T>(Guid tenantId, Func<IServiceProvider, Task<T>> work)
    {
        await using var scope = scopes.CreateAsyncScope();
        scope.ServiceProvider.GetRequiredService<TenantContext>().Set(tenantId);
        return await work(scope.ServiceProvider);
    }
}
