using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Design;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Nabd.Application;
using Nabd.Domain.Common;
using Nabd.Infrastructure.Persistence;

namespace Nabd.Infrastructure;

public static class DependencyInjection
{
    public const string ConnectionName = "Nabd";

    public static IServiceCollection AddInfrastructure(this IServiceCollection services, IConfiguration configuration)
    {
        var connection = configuration.GetConnectionString(ConnectionName);
        if (string.IsNullOrWhiteSpace(connection))
            throw new InvalidOperationException($"Set ConnectionStrings:{ConnectionName} in user-secrets or the environment. See backend/README.md.");
        // Automatic retries are off, because they do not work with the explicit transactions that booking needs.
        services.AddDbContext<NabdDbContext>(o => o.UseSqlServer(connection));
        return services;
    }
}

/// <summary>Lets "dotnet ef" run without starting the API. Creating a migration needs no database.</summary>
internal sealed class DesignTimeFactory : IDesignTimeDbContextFactory<NabdDbContext>
{
    public NabdDbContext CreateDbContext(string[] args)
    {
        var connection = Environment.GetEnvironmentVariable($"ConnectionStrings__{DependencyInjection.ConnectionName}");
        var options = new DbContextOptionsBuilder<NabdDbContext>().UseSqlServer(connection).Options;
        return new NabdDbContext(options, new TenantContext(), TimeProvider.System, new NoEvents());
    }

    private sealed class NoEvents : IDomainEventDispatcher
    {
        public Task DispatchAsync(IReadOnlyCollection<IDomainEvent> events, CancellationToken ct) => Task.CompletedTask;
    }
}
