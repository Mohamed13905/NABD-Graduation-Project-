using MediatR;
using Nabd.Domain.Common;

namespace Nabd.Application;

/// <summary>The clinic this request or job works for. Without one, tenant data cannot be read or written.</summary>
public interface ITenantContext
{
    Guid? TenantId { get; }
}

/// <summary>Set once per request or job, from a trusted source such as the signed-in user's token.</summary>
public sealed class TenantContext : ITenantContext
{
    public Guid? TenantId { get; private set; }

    public void Set(Guid tenantId)
    {
        if (tenantId == Guid.Empty) throw new ArgumentException("A tenant id is required.", nameof(tenantId));
        if (TenantId is { } current && current != tenantId) throw new InvalidOperationException("The tenant is already set and cannot change.");
        TenantId = tenantId;
    }
}

public interface IDomainEventDispatcher
{
    Task DispatchAsync(IReadOnlyCollection<IDomainEvent> events, CancellationToken ct);
}

/// <summary>Carries a domain event to its handlers, so the domain does not depend on MediatR.</summary>
public sealed record DomainEventNotification<TEvent>(TEvent Event) : INotification where TEvent : IDomainEvent;

public sealed class DomainEventDispatcher(IPublisher publisher) : IDomainEventDispatcher
{
    public async Task DispatchAsync(IReadOnlyCollection<IDomainEvent> events, CancellationToken ct)
    {
        foreach (var e in events)
            await publisher.Publish(Activator.CreateInstance(typeof(DomainEventNotification<>).MakeGenericType(e.GetType()), e)!, ct);
    }
}
