using System.ComponentModel.DataAnnotations;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using Nabd.Application;
using Nabd.Application.Conversations;

namespace Nabd.Infrastructure.Persistence;

public sealed class EmergencySettings
{
    [Range(1, 60)]
    public int EscalateAfterMinutes { get; init; } = 5;
}

/// <summary>Sends the second alert. The waiting time is read from the database, so a restart does not lose one.</summary>
public sealed class EmergencyEscalation(
    IServiceScopeFactory scopes, TenantRunner runner, IOptions<EmergencySettings> options, TimeProvider clock, ILogger<EmergencyEscalation> logger) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(TimeSpan.FromSeconds(15), clock);
        while (await timer.WaitForNextTickAsync(stoppingToken))
        {
            try
            {
                await RunAsync(stoppingToken);
            }
            catch (Exception e) when (e is not OperationCanceledException)
            {
                logger.LogError(e, "Checking for unanswered emergencies failed. It runs again in 15 seconds.");
            }
        }
    }

    public async Task<int> RunAsync(CancellationToken ct)
    {
        await using var scope = scopes.CreateAsyncScope();
        var after = TimeSpan.FromMinutes(options.Value.EscalateAfterMinutes);
        var limit = clock.GetUtcNow().UtcDateTime - after;
        var clinics = await scope.ServiceProvider.GetRequiredService<NabdDbContext>().Conversations.IgnoreQueryFilters()
            .Where(c => c.EmergencyRaisedAt <= limit && c.EmergencyAcknowledgedAt == null && c.EmergencyEscalatedAt == null).Select(c => c.TenantId).Distinct().ToListAsync(ct);
        var escalated = 0;
        foreach (var clinic in clinics)
            escalated += await runner.RunAsync(clinic, s => s.GetRequiredService<ISender>().Send(new EscalateEmergenciesCommand(after), ct));
        return escalated;
    }
}
