using FluentValidation;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Nabd.Domain.Catalogue;
using Nabd.Domain.Common;
using Nabd.Domain.Tenants;

namespace Nabd.Application.Clinics;

/// <summary>Public view. It leaves out the AI collection.</summary>
public sealed record SpecialtyDto(
    Guid Id, string Key, string NameEn, string NameAr, string DescriptionEn, string DescriptionAr, string Icon,
    SpecialtyModule Module, bool IsActive, bool IsBookable, bool AiEnabled)
{
    public static SpecialtyDto From(Specialty s) => new(
        s.Id, s.Key, s.Name.En, s.Name.Ar, s.Description.En, s.Description.Ar, s.Icon, s.Module, s.IsActive, s.IsBookable, s.IsAiEnabled);
}

public sealed record AdminSpecialtyDto(SpecialtyDto Specialty, string? QdrantCollectionName, string? RagConfigurationKey)
{
    public static AdminSpecialtyDto From(Specialty s) => new(SpecialtyDto.From(s), s.QdrantCollectionName, s.RagConfigurationKey);
}

public sealed record ListSpecialtiesQuery : IRequest<Result<IReadOnlyCollection<SpecialtyDto>>>;
public sealed record ListAllSpecialtiesQuery : IRequest<Result<IReadOnlyCollection<AdminSpecialtyDto>>>;

public sealed class ListSpecialtiesHandler(INabdDb db) :
    IRequestHandler<ListSpecialtiesQuery, Result<IReadOnlyCollection<SpecialtyDto>>>,
    IRequestHandler<ListAllSpecialtiesQuery, Result<IReadOnlyCollection<AdminSpecialtyDto>>>
{
    public async Task<Result<IReadOnlyCollection<SpecialtyDto>>> Handle(ListSpecialtiesQuery q, CancellationToken ct) =>
        (await db.Specialties.AsNoTracking().Where(s => s.IsActive).OrderBy(s => s.CreatedAt).ThenBy(s => s.Key).ToListAsync(ct)).Select(SpecialtyDto.From).ToArray();

    public async Task<Result<IReadOnlyCollection<AdminSpecialtyDto>>> Handle(ListAllSpecialtiesQuery q, CancellationToken ct) =>
        (await db.Specialties.AsNoTracking().OrderBy(s => s.CreatedAt).ThenBy(s => s.Key).ToListAsync(ct)).Select(AdminSpecialtyDto.From).ToArray();
}

public sealed record SpecialtyDetails(
    string? NameEn, string? NameAr, string? DescriptionEn, string? DescriptionAr, string Icon, SpecialtyModule Module, bool IsActive, bool IsBookable,
    bool AiEnabled, string? QdrantCollectionName, string? RagConfigurationKey);

/// <summary>Creates the specialty when the key is new in this clinic, and updates it otherwise.</summary>
public sealed record SaveSpecialtyCommand(string Key, SpecialtyDetails Details, bool MustExist) : IRequest<Result<AdminSpecialtyDto>>;

public sealed class SaveSpecialtyValidator : AbstractValidator<SaveSpecialtyCommand>
{
    public SaveSpecialtyValidator()
    {
        this.RequireText("name", x => x.Details.NameEn, x => x.Details.NameAr, TextLength.Short);
        this.RequireText("description", x => x.Details.DescriptionEn, x => x.Details.DescriptionAr, TextLength.Medium);
        RuleFor(x => x.Details.Icon).NotEmpty().MaximumLength(TextLength.Key);
        RuleFor(x => x.Details.Module).IsInEnum();
        RuleFor(x => x.Details.RagConfigurationKey).MaximumLength(TextLength.Key);
    }
}

public sealed class SaveSpecialtyHandler(INabdDb db) : IRequestHandler<SaveSpecialtyCommand, Result<AdminSpecialtyDto>>
{
    public async Task<Result<AdminSpecialtyDto>> Handle(SaveSpecialtyCommand c, CancellationToken ct)
    {
        var d = c.Details;
        var (name, description) = (ValidationRules.Text(d.NameEn, d.NameAr), ValidationRules.Text(d.DescriptionEn, d.DescriptionAr));
        var specialty = await db.Specialties.FirstOrDefaultAsync(s => s.Key == c.Key, ct);
        if (specialty is null && c.MustExist) return ClinicErrors.SpecialtyNotFound;
        if (specialty is not null && !c.MustExist) return Error.Conflict("specialty.key_taken", "This key is already used.");
        if (specialty is null)
        {
            var created = Specialty.Create(c.Key, name, description, d.Icon, d.Module);
            if (created.IsFailure) return created.Error;
            specialty = created.Value;
            db.Specialties.Add(specialty);
        }

        specialty.Update(name, description, d.Icon, d.IsBookable, d.Module);
        specialty.SetActive(d.IsActive);
        var ai = specialty.ConfigureAi(d.AiEnabled, d.QdrantCollectionName, d.RagConfigurationKey);
        if (ai.IsFailure) return ai.Error;

        // Checked across all clinics on purpose: sharing a collection would mix two clinics' or two specialties' documents.
        if (specialty.QdrantCollectionName is { } collection
            && await db.Specialties.IgnoreQueryFilters().AnyAsync(s => s.QdrantCollectionName == collection && s.Id != specialty.Id, ct))
            return Error.Conflict("specialty.collection_taken", "This collection name is not available.");
        await db.SaveChangesAsync(ct);
        return AdminSpecialtyDto.From(specialty);
    }
}

public static class ClinicErrors
{
    public static readonly Error SpecialtyNotFound = Error.NotFound("specialty.not_found", "Specialty not found.");
    public static readonly Error BranchNotFound = Error.NotFound("branch.not_found", "Branch not found.");
    public static readonly Error DoctorNotFound = Error.NotFound("doctor.not_found", "Doctor not found.");
    public static readonly Error EmailTaken = Error.Conflict("user.email_taken", "An account in this clinic already uses this email.");
}

public sealed record BranchDto(Guid Id, string NameEn, string NameAr, string AddressEn, string AddressAr, string Phone, bool IsActive)
{
    public static BranchDto From(Branch b) => new(b.Id, b.Name.En, b.Name.Ar, b.Address.En, b.Address.Ar, b.Phone.Value, b.IsActive);
}

public sealed record ListBranchesQuery(bool IncludeInactive) : IRequest<Result<IReadOnlyCollection<BranchDto>>>;

public sealed class ListBranchesHandler(INabdDb db) : IRequestHandler<ListBranchesQuery, Result<IReadOnlyCollection<BranchDto>>>
{
    public async Task<Result<IReadOnlyCollection<BranchDto>>> Handle(ListBranchesQuery q, CancellationToken ct) =>
        (await db.Branches.AsNoTracking().Where(b => q.IncludeInactive || b.IsActive).OrderBy(b => b.CreatedAt).ThenBy(b => b.Id).ToListAsync(ct)).Select(BranchDto.From).ToArray();
}

public sealed record BranchDetails(string? NameEn, string? NameAr, string? AddressEn, string? AddressAr, string Phone, bool IsActive);

/// <summary>Creates a branch when the id is empty, and updates it otherwise.</summary>
public sealed record SaveBranchCommand(Guid? Id, BranchDetails Details) : IRequest<Result<BranchDto>>;

public sealed class SaveBranchValidator : AbstractValidator<SaveBranchCommand>
{
    public SaveBranchValidator()
    {
        this.RequireText("name", x => x.Details.NameEn, x => x.Details.NameAr, TextLength.Short);
        this.RequireText("address", x => x.Details.AddressEn, x => x.Details.AddressAr, TextLength.Medium);
        RuleFor(x => x.Details.Phone).Creates(PhoneNumber.Create);
    }
}

public sealed class SaveBranchHandler(INabdDb db) : IRequestHandler<SaveBranchCommand, Result<BranchDto>>
{
    public async Task<Result<BranchDto>> Handle(SaveBranchCommand c, CancellationToken ct)
    {
        var d = c.Details;
        var (name, address, phone) = (ValidationRules.Text(d.NameEn, d.NameAr), ValidationRules.Text(d.AddressEn, d.AddressAr), PhoneNumber.Create(d.Phone).Value);
        Branch? branch;
        if (c.Id is null)
        {
            branch = Branch.Create(name, address, phone);
            db.Branches.Add(branch);
        }
        else
        {
            branch = await db.Branches.FirstOrDefaultAsync(b => b.Id == c.Id, ct);
            if (branch is null) return ClinicErrors.BranchNotFound;
            branch.Update(name, address, phone);
        }

        branch.SetActive(d.IsActive);
        await db.SaveChangesAsync(ct);
        return BranchDto.From(branch);
    }
}
