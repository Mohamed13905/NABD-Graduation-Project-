namespace Nabd.Domain.Catalogue;

/// <summary>Extra features a specialty turns on. Access rules check this, never a specialty's name.</summary>
public enum SpecialtyModule { None, PhysicalTherapy }

public sealed class Specialty : TenantAggregate
{
    private Specialty() { }

    /// <summary>Stable name used by the frontend and n8n. Never changes.</summary>
    public string Key { get; private set; } = null!;
    public LocalizedText Name { get; private set; } = null!;
    public LocalizedText Description { get; private set; } = null!;
    public string Icon { get; private set; } = null!;
    public SpecialtyModule Module { get; private set; }
    public bool IsActive { get; private set; } = true;
    public bool IsBookable { get; private set; } = true;
    public bool IsAiEnabled { get; private set; }

    /// <summary>The only Qdrant collection this specialty may read. Unique across all clinics.</summary>
    public string? QdrantCollectionName { get; private set; }

    /// <summary>Optional n8n setting, for a specialty that needs its own prompt or model.</summary>
    public string? RagConfigurationKey { get; private set; }

    public static Result<Specialty> Create(string key, LocalizedText name, LocalizedText description, string icon, SpecialtyModule module = SpecialtyModule.None)
    {
        if (!Text.IsKey(key))
            return Error.Validation("specialty.key", "Use lowercase letters, digits and underscores, starting with a letter.");
        return new Specialty { Key = key, Name = name, Description = description, Icon = icon.Trim(), Module = module };
    }

    public void Update(LocalizedText name, LocalizedText description, string icon, bool isBookable, SpecialtyModule module) =>
        (Name, Description, Icon, IsBookable, Module) = (name, description, icon.Trim(), isBookable, module);

    public void SetActive(bool isActive) => IsActive = isActive;

    /// <summary>Running conversations keep the collection they started with.</summary>
    public Result ConfigureAi(bool enabled, string? qdrantCollectionName, string? ragConfigurationKey)
    {
        var collection = Text.Clean(qdrantCollectionName);
        if (collection is not null && !Text.IsKey(collection))
            return Error.Validation("specialty.collection", "The collection name may use lowercase letters, digits, dashes and underscores.");
        if (enabled && collection is null)
            return Error.Validation("specialty.collection_required", "Set the specialty's own Qdrant collection before turning on AI chat.");
        (IsAiEnabled, QdrantCollectionName, RagConfigurationKey) = (enabled, collection, Text.Clean(ragConfigurationKey));
        return Result.Success();
    }
}
