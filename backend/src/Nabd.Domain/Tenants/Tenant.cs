namespace Nabd.Domain.Tenants;

public enum ThemeMode { Light, Dark, System }
public enum Language { Ar, En }

/// <summary>How a clinic looks. Colours are #rrggbb.</summary>
public sealed record Branding
{
    private Branding(string? logoUrl, string primaryColor, string secondaryColor, ThemeMode theme, Language language) =>
        (LogoUrl, PrimaryColor, SecondaryColor, Theme, Language) = (logoUrl, primaryColor, secondaryColor, theme, language);

    public string? LogoUrl { get; }
    public string PrimaryColor { get; }
    public string SecondaryColor { get; }
    public ThemeMode Theme { get; }
    public Language Language { get; }

    public static Branding Default { get; } = new(null, "#0B8FAC", "#7BC1B7", ThemeMode.Light, Language.Ar);

    public static Result<Branding> Create(string? logoUrl, string primaryColor, string secondaryColor, ThemeMode theme, Language language)
    {
        if (!IsColor(primaryColor) || !IsColor(secondaryColor))
            return Error.Validation("branding.color", "Colours must look like #0B8FAC.");
        logoUrl = Text.Clean(logoUrl);
        if (logoUrl is not null && !(Uri.TryCreate(logoUrl, UriKind.Absolute, out var uri) && uri.Scheme == Uri.UriSchemeHttps))
            return Error.Validation("branding.logo", "The logo must be an https link.");
        return new Branding(logoUrl, primaryColor.ToUpperInvariant(), secondaryColor.ToUpperInvariant(), theme, language);
    }

    private static bool IsColor(string? value) => value is { Length: 7 } && value[0] == '#' && value.Skip(1).All(char.IsAsciiHexDigit);
}

/// <summary>A clinic that uses the platform. The only entity, with its webhook log, that is not inside a tenant.</summary>
public sealed class Tenant : AggregateRoot
{
    private Tenant() { }

    /// <summary>Identifies the clinic in addresses. Never changes.</summary>
    public string Slug { get; private set; } = null!;
    public LocalizedText Name { get; private set; } = null!;
    public Branding Branding { get; private set; } = Branding.Default;
    public Email ContactEmail { get; private set; } = null!;
    public PhoneNumber ContactPhone { get; private set; } = null!;
    public string TimeZoneId { get; private set; } = null!;
    public string? PowerBiUrl { get; private set; }
    public bool IsActive { get; private set; } = true;

    public static Result<Tenant> Create(string slug, LocalizedText name, Email contactEmail, PhoneNumber contactPhone, string timeZoneId = "Africa/Cairo")
    {
        if (!Text.IsKey(slug))
            return Error.Validation("tenant.slug", "Use lowercase letters, digits and dashes, starting with a letter.");
        if (!TimeZoneInfo.TryFindSystemTimeZoneById(timeZoneId, out _))
            return Error.Validation("tenant.time_zone", "Unknown time zone.");
        return new Tenant { Slug = slug, Name = name, ContactEmail = contactEmail, ContactPhone = contactPhone, TimeZoneId = timeZoneId };
    }

    public void UpdateProfile(LocalizedText name, Email contactEmail, PhoneNumber contactPhone) =>
        (Name, ContactEmail, ContactPhone) = (name, contactEmail, contactPhone);

    public void ApplyBranding(Branding branding) => Branding = branding;

    public Result SetPowerBiUrl(string? url)
    {
        url = Text.Clean(url);
        if (url is not null && !url.StartsWith("https://app.powerbi.com/", StringComparison.Ordinal))
            return Error.Validation("tenant.power_bi", "Use a link that starts with https://app.powerbi.com/.");
        PowerBiUrl = url;
        return Result.Success();
    }

    public void SetActive(bool isActive) => IsActive = isActive;
}

public sealed class Branch : TenantAggregate
{
    private Branch() { }

    public LocalizedText Name { get; private set; } = null!;
    public LocalizedText Address { get; private set; } = null!;
    public PhoneNumber Phone { get; private set; } = null!;
    public bool IsActive { get; private set; } = true;

    public static Branch Create(LocalizedText name, LocalizedText address, PhoneNumber phone) =>
        new() { Name = name, Address = address, Phone = phone };

    public void Update(LocalizedText name, LocalizedText address, PhoneNumber phone) => (Name, Address, Phone) = (name, address, phone);
    public void SetActive(bool isActive) => IsActive = isActive;
}
