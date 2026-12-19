using FluentValidation;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Nabd.Domain.Common;
using Nabd.Domain.Patients;

namespace Nabd.Application.Access;

public sealed record InsuranceDto(string ProviderEn, string ProviderAr, string PolicyNumber, int CoveragePercent, DateOnly ValidUntil);

public sealed record PatientDto(
    Guid Id, string NameEn, string NameAr, DateOnly DateOfBirth, Gender Gender, string? Phone, string? Area, string? BloodType,
    IReadOnlyCollection<string> Allergies, IReadOnlyCollection<string> Chronic, IReadOnlyCollection<string> OtherHistory, InsuranceDto? Insurance)
{
    public static PatientDto From(Patient p) => new(
        p.Id, p.Name.En, p.Name.Ar, p.DateOfBirth, p.Gender, p.Phone?.Value, p.Area, p.BloodType,
        Names(p, c => c.Kind == ConditionKind.Allergy),
        Names(p, c => c.Kind == ConditionKind.Chronic),
        Names(p, c => c.Kind is not (ConditionKind.Allergy or ConditionKind.Chronic)),
        p.Insurance is { } i ? new(i.ProviderEn, i.ProviderAr, i.PolicyNumber, i.CoveragePercent, i.ValidUntil) : null);

    private static string[] Names(Patient p, Func<PatientCondition, bool> filter) => [.. p.Conditions.Where(filter).Select(c => c.Name).Order()];
}

public sealed record PatientListItem(Guid Id, string NameEn, string NameAr, DateOnly DateOfBirth, Gender Gender);
public sealed record Page<T>(IReadOnlyCollection<T> Items, int Total);

/// <summary>The patients this doctor may see.</summary>
public sealed record ListPatientsQuery(string? Search, int PageNumber = 1) : IRequest<Result<Page<PatientListItem>>>;

public sealed class ListPatientsHandler(AccessRules access) : IRequestHandler<ListPatientsQuery, Result<Page<PatientListItem>>>
{
    public async Task<Result<Page<PatientListItem>>> Handle(ListPatientsQuery q, CancellationToken ct)
    {
        const int size = 50;
        var patients = await access.PatientsAsync(ct);
        if (q.Search?.Trim() is { Length: > 0 } text) patients = patients.Where(p => p.Name.En.Contains(text) || p.Name.Ar.Contains(text));
        var items = await patients.OrderBy(p => p.Name.En).ThenBy(p => p.Id).Skip((Math.Clamp(q.PageNumber, 1, 10_000) - 1) * size).Take(size)
            .Select(p => new PatientListItem(p.Id, p.Name.En, p.Name.Ar, p.DateOfBirth, p.Gender)).ToListAsync(ct);
        return new Page<PatientListItem>(items, await patients.CountAsync(ct));
    }
}

public sealed record GetPatientQuery(Guid Id) : IRequest<Result<PatientDto>>;

public sealed class GetPatientHandler(AccessRules access) : IRequestHandler<GetPatientQuery, Result<PatientDto>>
{
    public async Task<Result<PatientDto>> Handle(GetPatientQuery q, CancellationToken ct)
    {
        var p = await (await access.PatientsAsync(ct)).AsNoTracking().Include(p => p.Conditions).FirstOrDefaultAsync(p => p.Id == q.Id, ct);
        return p is null ? Error.NotFound("patient.not_found", "Patient not found.") : PatientDto.From(p);
    }
}

public sealed record GetProfileQuery : IRequest<Result<PatientDto>>;

public sealed class GetProfileHandler(INabdDb db, ICurrentUser user) : IRequestHandler<GetProfileQuery, Result<PatientDto>>
{
    public async Task<Result<PatientDto>> Handle(GetProfileQuery q, CancellationToken ct) =>
        PatientDto.From(await db.Patients.AsNoTracking().Include(p => p.Conditions).SingleAsync(p => p.UserId == user.UserId, ct));
}

/// <summary>Insurance is missing on purpose: only the clinic may change it.</summary>
public sealed record UpdateProfileCommand(
    string? NameEn, string? NameAr, DateOnly DateOfBirth, string? Phone, string? Area, string? BloodType,
    IReadOnlyCollection<string>? Allergies, IReadOnlyCollection<string>? Chronic) : IRequest<Result<PatientDto>>;

public sealed class UpdateProfileValidator : AbstractValidator<UpdateProfileCommand>
{
    public UpdateProfileValidator()
    {
        this.RequireText("name", x => x.NameEn, x => x.NameAr, TextLength.Short);
        RuleFor(x => x.Phone).Creates(PhoneNumber.Create).When(x => !string.IsNullOrWhiteSpace(x.Phone));
        RuleFor(x => x.Area).MaximumLength(TextLength.Short);
        RuleFor(x => x.Allergies).Must(BeShortList).WithMessage("Use at most 50 short entries.");
        RuleFor(x => x.Chronic).Must(BeShortList).WithMessage("Use at most 50 short entries.");
    }

    private static bool BeShortList(IReadOnlyCollection<string>? items) => items is null || (items.Count <= 50 && items.All(i => i is { Length: <= TextLength.Short }));
}

public sealed class UpdateProfileHandler(INabdDb db, ICurrentUser current, TimeProvider clock) : IRequestHandler<UpdateProfileCommand, Result<PatientDto>>
{
    public async Task<Result<PatientDto>> Handle(UpdateProfileCommand c, CancellationToken ct)
    {
        var patient = await db.Patients.Include(p => p.Conditions).SingleAsync(p => p.UserId == current.UserId, ct);
        var name = ValidationRules.Text(c.NameEn, c.NameAr);
        var phone = string.IsNullOrWhiteSpace(c.Phone) ? null : PhoneNumber.Create(c.Phone).Value;
        var updated = patient.UpdateProfile(name, c.DateOfBirth, phone, c.Area, c.BloodType, DateOnly.FromDateTime(clock.GetUtcNow().UtcDateTime));
        if (updated.IsFailure) return updated.Error;
        if (c.Allergies is not null) patient.SetConditions(ConditionKind.Allergy, c.Allergies);
        if (c.Chronic is not null) patient.SetConditions(ConditionKind.Chronic, c.Chronic);
        (await db.Users.SingleAsync(u => u.Id == current.UserId, ct)).Rename(name);
        await db.SaveChangesAsync(ct);
        return PatientDto.From(patient);
    }
}
