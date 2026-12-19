namespace Nabd.Domain.Common;

/// <summary>Something that happened in the domain. Published after the change is saved.</summary>
public interface IDomainEvent;

/// <summary>Belongs to one clinic. The database context sets the tenant and filters every query by it.</summary>
public interface ITenantScoped
{
    Guid TenantId { get; }
}

public abstract class Entity
{
    public Guid Id { get; private set; } = SequentialGuid.NewGuid();

    /// <summary>Set by the database context, in UTC.</summary>
    public DateTime CreatedAt { get; private set; }
    public DateTime? UpdatedAt { get; private set; }
}

public abstract class TenantEntity : Entity, ITenantScoped
{
    public Guid TenantId { get; private set; }
}

/// <summary>Entry point to a group of entities that change together.</summary>
public abstract class AggregateRoot : Entity
{
    private readonly List<IDomainEvent> _events = [];

    /// <summary>Changes on every save. A stale value means someone else edited the record first.</summary>
    public byte[] RowVersion { get; private set; } = [];

    public IReadOnlyList<IDomainEvent> DomainEvents => _events;
    public void ClearDomainEvents() => _events.Clear();
    protected void Raise(IDomainEvent domainEvent) => _events.Add(domainEvent);
}

public abstract class TenantAggregate : AggregateRoot, ITenantScoped
{
    public Guid TenantId { get; private set; }
}
