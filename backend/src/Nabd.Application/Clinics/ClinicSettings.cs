using FluentValidation;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Nabd.Application.Auth;
using Nabd.Domain.Common;
using Nabd.Domain.Identity;
using Nabd.Domain.Physiotherapy;
using Nabd.Domain.Tenants;

namespace Nabd.Application.Clinics;

/// <summary>Public, so the sign-in page can show the clinic's own name and colours.</summary>
public sealed record ClinicDto(
    string Slug, string NameEn, string NameAr, string ContactEmail, string ContactPhone, string TimeZoneId,
    string? LogoUrl, string PrimaryColor, string SecondaryColor, ThemeMode Theme, Language Language)
{
    public static ClinicDto From(Tenant t) => new(
        t.Slug, t.Name.En, t.Name.Ar, t.ContactEmail.Value, t.ContactPhone.Value, t.TimeZoneId,
        t.Branding.LogoUrl, t.Branding.PrimaryColor, t.Branding.SecondaryColor, t.Branding.Theme, t.Branding.Language);
}

public sealed record GetClinicQuery : IRequest<Result<ClinicDto>>;

public sealed class GetClinicHandler(INabdDb db, ITenantContext tenant) : IRequestHandler<GetClinicQuery, Result<ClinicDto>>
{
    public async Task<Result<ClinicDto>> Handle(GetClinicQuery q, CancellationToken ct) =>
        ClinicDto.From(await db.Tenants.AsNoTracking().SingleAsync(t => t.Id == tenant.TenantId, ct));
}

public sealed record UpdateClinicCommand(
    string? NameEn, string? NameAr, string ContactEmail, string ContactPhone,
    string? LogoUrl, string PrimaryColor, string SecondaryColor, ThemeMode Theme, Language Language) : IRequest<Result<ClinicDto>>;

public sealed class UpdateClinicValidator : AbstractValidator<UpdateClinicCommand>
{
    public UpdateClinicValidator()
    {
        this.RequireText("name", x => x.NameEn, x => x.NameAr, TextLength.Short);
        RuleFor(x => x.ContactEmail).Creates(Email.Create);
        RuleFor(x => x.ContactPhone).Creates(PhoneNumber.Create);
        RuleFor(x => x.LogoUrl).MaximumLength(TextLength.Medium);
        RuleFor(x => x.Theme).IsInEnum();
        RuleFor(x => x.Language).IsInEnum();
    }
}

public sealed class UpdateClinicHandler(INabdDb db, ITenantContext tenant) : IRequestHandler<UpdateClinicCommand, Result<ClinicDto>>
{
    public async Task<Result<ClinicDto>> Handle(UpdateClinicCommand c, CancellationToken ct)
    {
        var branding = Branding.Create(c.LogoUrl, c.PrimaryColor, c.SecondaryColor, c.Theme, c.Language);
        if (branding.IsFailure) return branding.Error;
        var clinic = await db.Tenants.SingleAsync(t => t.Id == tenant.TenantId, ct);
        clinic.UpdateProfile(ValidationRules.Text(c.NameEn, c.NameAr), Email.Create(c.ContactEmail).Value, PhoneNumber.Create(c.ContactPhone).Value);
        clinic.ApplyBranding(branding.Value);
        await db.SaveChangesAsync(ct);
        return ClinicDto.From(clinic);
    }
}

public sealed record PowerBiDto(string? Url);
public sealed record GetPowerBiQuery : IRequest<Result<PowerBiDto>>;

public sealed class GetPowerBiHandler(INabdDb db, ITenantContext tenant) : IRequestHandler<GetPowerBiQuery, Result<PowerBiDto>>
{
    public async Task<Result<PowerBiDto>> Handle(GetPowerBiQuery q, CancellationToken ct) =>
        new PowerBiDto(await db.Tenants.Where(t => t.Id == tenant.TenantId).Select(t => t.PowerBiUrl).SingleAsync(ct));
}

public sealed record SetPowerBiCommand(string? Url) : IRequest<Result<PowerBiDto>>;

public sealed class SetPowerBiHandler(INabdDb db, ITenantContext tenant) : IRequestHandler<SetPowerBiCommand, Result<PowerBiDto>>
{
    public async Task<Result<PowerBiDto>> Handle(SetPowerBiCommand c, CancellationToken ct)
    {
        if (c.Url?.Length > TextLength.Medium) return Error.Validation("tenant.power_bi", "The link is too long.");
        var clinic = await db.Tenants.SingleAsync(t => t.Id == tenant.TenantId, ct);
        var set = clinic.SetPowerBiUrl(c.Url);
        if (set.IsFailure) return set.Error;
        await db.SaveChangesAsync(ct);
        return new PowerBiDto(clinic.PowerBiUrl);
    }
}

// Platform administration: the only requests that work across clinics.

public sealed record ClinicListItem(Guid Id, string Slug, string NameEn, string NameAr, bool IsActive, DateTime CreatedAt);
public sealed record ListClinicsQuery : IRequest<Result<IReadOnlyCollection<ClinicListItem>>>;

public sealed class ListClinicsHandler(INabdDb db) : IRequestHandler<ListClinicsQuery, Result<IReadOnlyCollection<ClinicListItem>>>
{
    public async Task<Result<IReadOnlyCollection<ClinicListItem>>> Handle(ListClinicsQuery q, CancellationToken ct) =>
        await db.Tenants.OrderBy(t => t.Slug).Select(t => new ClinicListItem(t.Id, t.Slug, t.Name.En, t.Name.Ar, t.IsActive, t.CreatedAt)).ToArrayAsync(ct);
}

/// <summary>Creates a clinic, its first admin and the default exercises together, and emails the admin how to set a password.</summary>
public sealed record CreateClinicCommand(
    string Slug, string? NameEn, string? NameAr, string ContactEmail, string ContactPhone, string TimeZoneId,
    string AdminEmail, string? AdminNameEn, string? AdminNameAr) : IRequest<Result<ClinicListItem>>;

public sealed class CreateClinicValidator : AbstractValidator<CreateClinicCommand>
{
    public CreateClinicValidator()
    {
        this.RequireText("name", x => x.NameEn, x => x.NameAr, TextLength.Short);
        this.RequireText("adminName", x => x.AdminNameEn, x => x.AdminNameAr, TextLength.Short);
        RuleFor(x => x.ContactEmail).Creates(Email.Create);
        RuleFor(x => x.AdminEmail).Creates(Email.Create);
        RuleFor(x => x.ContactPhone).Creates(PhoneNumber.Create);
    }
}

public sealed class CreateClinicHandler(INabdDb db, TenantRunner runner) : IRequestHandler<CreateClinicCommand, Result<ClinicListItem>>
{
    public async Task<Result<ClinicListItem>> Handle(CreateClinicCommand c, CancellationToken ct)
    {
        var created = Tenant.Create(c.Slug, ValidationRules.Text(c.NameEn, c.NameAr), Email.Create(c.ContactEmail).Value, PhoneNumber.Create(c.ContactPhone).Value, c.TimeZoneId);
        if (created.IsFailure) return created.Error;
        var clinic = created.Value;
        if (await db.Tenants.AnyAsync(t => t.Slug == clinic.Slug, ct)) return Error.Conflict("tenant.slug_taken", "Another clinic already uses this address.");

        return await runner.RunAsync<Result<ClinicListItem>>(clinic.Id, async services =>
        {
            var own = services.GetRequiredService<INabdDb>();
            own.Tenants.Add(clinic);
            own.Exercises.AddRange(ExerciseLibrary.Missing([]));
            var email = services.GetRequiredService<StaffInvitations>().Add(Email.Create(c.AdminEmail).Value, ValidationRules.Text(c.AdminNameEn, c.AdminNameAr), UserRole.Admin).Invitation;
            await own.SaveChangesAsync(ct);
            services.GetRequiredService<IEmailQueue>().Enqueue(email);
            return new ClinicListItem(clinic.Id, clinic.Slug, clinic.Name.En, clinic.Name.Ar, clinic.IsActive, clinic.CreatedAt);
        });
    }
}

/// <summary>Turning a clinic off signs everyone in it out at once.</summary>
public sealed record SetClinicActiveCommand(Guid Id, bool IsActive) : IRequest<Result>;

public sealed class SetClinicActiveHandler(INabdDb db, ITenantContext tenant) : IRequestHandler<SetClinicActiveCommand, Result>
{
    public async Task<Result> Handle(SetClinicActiveCommand c, CancellationToken ct)
    {
        if (c.Id == tenant.TenantId) return Error.Conflict("tenant.own_clinic", "You cannot turn off the clinic you are signed in to.");
        var clinic = await db.Tenants.FirstOrDefaultAsync(t => t.Id == c.Id, ct);
        if (clinic is null) return Error.NotFound("tenant.not_found", "Clinic not found.");
        clinic.SetActive(c.IsActive);
        await db.SaveChangesAsync(ct);
        return Result.Success();
    }
}

/// <summary>Creates staff accounts with no usable password. The owner sets one with a code sent to their email.</summary>
public sealed class StaffInvitations(INabdDb db, IPasswordService passwords)
{
    public (User User, EmailMessage Invitation) Add(Email email, LocalizedText name, UserRole role)
    {
        var user = User.Register(email, name, passwords.Hash($"{Guid.NewGuid():N}{Guid.NewGuid():N}"), role);
        db.Users.Add(user);
        return (user, EmailTexts.Invitation(email));
    }
}
