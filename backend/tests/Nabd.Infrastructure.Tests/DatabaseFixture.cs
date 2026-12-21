using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;
using Nabd.Application;
using Nabd.Domain.Catalogue;
using Nabd.Domain.Common;
using Nabd.Domain.Doctors;
using Nabd.Domain.Identity;
using Nabd.Domain.Patients;
using Nabd.Domain.Tenants;
using Nabd.Domain.Tests;
using Nabd.Infrastructure.Persistence;

namespace Nabd.Infrastructure.Tests;

/// <summary>
/// Creates a new, uniquely named database from the migrations and drops it afterwards. It never touches another database.
/// Set NABD_TEST_SQL_SERVER to use a server other than the local SQL Express, and NABD_TEST_SQL_USER and NABD_TEST_SQL_PASSWORD to sign in with a SQL login.
/// </summary>
public sealed class DatabaseFixture : IAsyncLifetime
{
    private readonly string _connection = NewConnection();

    private static string NewConnection()
    {
        var builder = new SqlConnectionStringBuilder
        {
            DataSource = Environment.GetEnvironmentVariable("NABD_TEST_SQL_SERVER") ?? @".\SQLEXPRESS",
            InitialCatalog = $"NabdTest_{Guid.NewGuid():N}",
            TrustServerCertificate = true,
        };
        if (Environment.GetEnvironmentVariable("NABD_TEST_SQL_USER") is { Length: > 0 } user)
            (builder.UserID, builder.Password) = (user, Environment.GetEnvironmentVariable("NABD_TEST_SQL_PASSWORD") ?? "");
        else
            builder.IntegratedSecurity = true;
        return builder.ConnectionString;
    }

    internal RecordingDispatcher Events { get; } = new();

    public async Task InitializeAsync()
    {
        await using var db = Open(null);
        await db.Database.MigrateAsync();
    }

    public async Task DisposeAsync()
    {
        await using var db = Open(null);
        await db.Database.EnsureDeletedAsync();
    }

    public NabdDbContext Open(Guid? tenantId)
    {
        var tenant = new TenantContext();
        if (tenantId is { } id) tenant.Set(id);
        return new NabdDbContext(new DbContextOptionsBuilder<NabdDbContext>().UseSqlServer(_connection).Options, tenant, TimeProvider.System, Events);
    }

    /// <summary>A clinic with one branch, AI specialty, doctor and patient.</summary>
    internal async Task<Clinic> CreateClinicAsync()
    {
        var code = Guid.NewGuid().ToString("N");
        var phone = PhoneNumber.Create("+201000000000").Value;
        var tenant = Tenant.Create($"clinic-{code}", Samples.Text("Clinic"), Email.Create("clinic@example.com").Value, phone).Value;
        await using (var db = Open(null))
        {
            db.Add(tenant);
            await db.SaveChangesAsync();
        }

        User NewUser(string name, UserRole role) => User.Register(Email.Create($"{name}@example.com").Value, Samples.Text(name), "hash", role);
        var (doctorUser, patientUser) = (NewUser("doctor", UserRole.Doctor), NewUser("patient", UserRole.Patient));
        var branch = Branch.Create(Samples.Text("Branch"), Samples.Text("Address"), phone);
        var specialty = Samples.Specialty(collection: $"c{code}");
        var doctor = Samples.Doctor(specialty, doctorUser.Id);
        doctor.AddSchedule(branch.Id, DayOfWeek.Sunday, new(9, 0), new(12, 0), 30);
        var patient = Patient.Create(patientUser.Id, Samples.Text("Patient"), new(1990, 1, 1), Gender.Female, new(2027, 1, 1)).Value;
        patient.AddCondition(ConditionKind.Allergy, "Penicillin", null);
        await using (var db = Open(tenant.Id))
        {
            db.AddRange(doctorUser, patientUser, branch, specialty, doctor, patient);
            await db.SaveChangesAsync();
        }

        return new(tenant.Id, branch, specialty, doctor, patient);
    }
}

internal sealed record Clinic(Guid TenantId, Branch Branch, Specialty Specialty, Doctor Doctor, Patient Patient);

internal sealed class RecordingDispatcher : IDomainEventDispatcher
{
    public System.Collections.Concurrent.ConcurrentQueue<IDomainEvent> Sent { get; } = new();

    public Task DispatchAsync(IReadOnlyCollection<IDomainEvent> events, CancellationToken ct)
    {
        foreach (var e in events) Sent.Enqueue(e);
        return Task.CompletedTask;
    }
}
