using MediatR;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using Nabd.Application;
using Nabd.Application.Appointments;
using Nabd.Domain.Appointments;

namespace Nabd.Infrastructure.Persistence;

/// <summary>Gives back times that were held but not paid for. Until it runs, booking already treats them as free.</summary>
public sealed class HoldExpiry(IServiceScopeFactory scopes, TenantRunner runner, TimeProvider clock, ILogger<HoldExpiry> logger) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(TimeSpan.FromSeconds(30), clock);
        while (await timer.WaitForNextTickAsync(stoppingToken))
        {
            try
            {
                await RunAsync(stoppingToken);
            }
            catch (Exception e) when (e is not OperationCanceledException)
            {
                logger.LogError(e, "Releasing unpaid bookings failed. It runs again in 30 seconds.");
            }
        }
    }

    public async Task<int> RunAsync(CancellationToken ct)
    {
        await using var scope = scopes.CreateAsyncScope();
        var limit = clock.GetUtcNow().UtcDateTime - ExpireHoldsCommand.PaymentGrace;
        var clinics = await scope.ServiceProvider.GetRequiredService<NabdDbContext>().Appointments.IgnoreQueryFilters()
            .Where(a => a.Status == AppointmentStatus.Held && a.HoldExpiresAt <= limit).Select(a => a.TenantId).Distinct().ToListAsync(ct);
        var released = 0;
        foreach (var clinic in clinics)
            released += await runner.RunAsync(clinic, s => s.GetRequiredService<ISender>().Send(new ExpireHoldsCommand(), ct));
        return released;
    }
}
