using MediatR;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using Nabd.Application;
using Nabd.Application.Conversations;
using Nabd.Domain.Conversations;

namespace Nabd.Infrastructure.Persistence;

/// <summary>
/// Asks n8n for the AI Review summary of conversations that ended. Ending a conversation never waits for the AI,
/// and what is still missing is read from the database, so a restart loses nothing.
/// </summary>
public sealed class AiSummaries(IServiceScopeFactory scopes, TenantRunner runner, TimeProvider clock, ILogger<AiSummaries> logger) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(TimeSpan.FromSeconds(10), clock);
        while (await timer.WaitForNextTickAsync(stoppingToken))
        {
            try
            {
                await RunAsync(stoppingToken);
            }
            catch (Exception e) when (e is not OperationCanceledException)
            {
                logger.LogError(e, "Asking the AI for review summaries failed. It runs again in 10 seconds.");
            }
        }
    }

    public async Task<int> RunAsync(CancellationToken ct)
    {
        await using var scope = scopes.CreateAsyncScope();
        var retryBefore = clock.GetUtcNow().UtcDateTime - ConversationReview.SummaryRetryAfter;
        var clinics = await scope.ServiceProvider.GetRequiredService<NabdDbContext>().Conversations.IgnoreQueryFilters()
            .Where(c => c.Status == ConversationStatus.PendingDoctorReview && c.Review!.Overview == null
                && c.Review.SummaryAttempts < ConversationReview.MaxSummaryAttempts && (c.Review.SummaryRequestedAt == null || c.Review.SummaryRequestedAt <= retryBefore))
            .Select(c => c.TenantId).Distinct().ToListAsync(ct);
        var done = 0;
        foreach (var clinic in clinics)
        {
            try
            {
                done += await runner.RunAsync(clinic, s => s.GetRequiredService<ISender>().Send(new SummariseConversationsCommand(), ct));
            }
            catch (DbUpdateConcurrencyException)
            {
                // Another server claimed the same conversations first.
            }
        }

        return done;
    }
}

/// <summary>Finds the clinic of a conversation that n8n reports on. The callback carries no clinic of its own.</summary>
public sealed class ConversationClinics(NabdDbContext db)
{
    public Task<Guid?> FindAsync(Guid conversationId, CancellationToken ct) =>
        db.Conversations.IgnoreQueryFilters().Where(c => c.Id == conversationId).Select(c => (Guid?)c.TenantId).FirstOrDefaultAsync(ct);
}
