using FluentValidation;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Nabd.Application.Access;
using Nabd.Domain.Catalogue;
using Nabd.Domain.Common;
using Nabd.Domain.Doctors;
using Nabd.Domain.Identity;

namespace Nabd.Application.Clinics;

public sealed record ScheduleDto(Guid Id, Guid BranchId, DayOfWeek Day, TimeOnly StartTime, TimeOnly EndTime, int SlotMinutes);

public sealed record DoctorDto(
    Guid Id, string NameEn, string NameAr, string TitleEn, string TitleAr, string BioEn, string BioAr, int Years, decimal Fee, string Currency,
    bool IsActive, IReadOnlyCollection<string> SpecialtyKeys, IReadOnlyCollection<ScheduleDto> Schedules)
{
    public static DoctorDto From(Doctor d, IReadOnlyDictionary<Guid, Specialty> specialties) => new(
        d.Id, d.Name.En, d.Name.Ar, d.Title.En, d.Title.Ar, d.Bio.En, d.Bio.Ar, d.YearsOfExperience, d.ConsultationFee.Amount, d.ConsultationFee.Currency,
        d.IsActive,
        [.. d.Specialties.Where(s => specialties.ContainsKey(s.SpecialtyId)).Select(s => specialties[s.SpecialtyId].Key).Order()],
        [.. d.Schedules.OrderBy(s => s.Day).ThenBy(s => s.StartTime).Select(s => new ScheduleDto(s.Id, s.BranchId, s.Day, s.StartTime, s.EndTime, s.SlotMinutes))]);
}

/// <summary>Patients see active doctors in active specialties. Admins may include the rest.</summary>
public sealed record ListDoctorsQuery(string? SpecialtyKey, bool IncludeInactive) : IRequest<Result<IReadOnlyCollection<DoctorDto>>>;

public sealed class ListDoctorsHandler(INabdDb db) : IRequestHandler<ListDoctorsQuery, Result<IReadOnlyCollection<DoctorDto>>>
{
    public async Task<Result<IReadOnlyCollection<DoctorDto>>> Handle(ListDoctorsQuery q, CancellationToken ct)
    {
        var specialties = await db.Specialties.AsNoTracking().Where(s => q.IncludeInactive || s.IsActive).ToDictionaryAsync(s => s.Id, ct);
        var wanted = specialties.Values.Where(s => q.SpecialtyKey is null || s.Key == q.SpecialtyKey).Select(s => s.Id).ToList();
        var doctors = await db.Doctors.AsNoTracking().Include(d => d.Specialties).Include(d => d.Schedules)
            .Where(d => (q.IncludeInactive || d.IsActive) && d.Specialties.Any(s => wanted.Contains(s.SpecialtyId)))
            .OrderBy(d => d.Name.En).ThenBy(d => d.Id).ToListAsync(ct);
        return doctors.Select(d => DoctorDto.From(d, specialties)).ToArray();
    }
}

public sealed record DoctorDetails(
    string? NameEn, string? NameAr, string? TitleEn, string? TitleAr, string? BioEn, string? BioAr, int Years, decimal Fee,
    IReadOnlyCollection<string> SpecialtyKeys, bool IsActive);

/// <summary>Creates a doctor with an account when the id is empty, and updates the doctor otherwise. Email is only for new doctors.</summary>
public sealed record SaveDoctorCommand(Guid? Id, string? Email, DoctorDetails Details) : IRequest<Result<DoctorDto>>;

public sealed class SaveDoctorValidator : AbstractValidator<SaveDoctorCommand>
{
    public SaveDoctorValidator()
    {
        this.RequireText("name", x => x.Details.NameEn, x => x.Details.NameAr, TextLength.Short);
        this.RequireText("title", x => x.Details.TitleEn, x => x.Details.TitleAr, TextLength.Short);
        this.RequireText("bio", x => x.Details.BioEn, x => x.Details.BioAr, TextLength.Long);
        RuleFor(x => x.Email).Creates(Email.Create).When(x => x.Id is null);
        RuleFor(x => x.Details.Fee).Creates(fee => Money.Create(fee));
        RuleFor(x => x.Details.SpecialtyKeys).NotEmpty().WithMessage("Choose at least one specialty.");
    }
}

public sealed class SaveDoctorHandler(INabdDb db, StaffInvitations staff, IEmailQueue emails) : IRequestHandler<SaveDoctorCommand, Result<DoctorDto>>
{
    public async Task<Result<DoctorDto>> Handle(SaveDoctorCommand c, CancellationToken ct)
    {
        var d = c.Details;
        var specialties = await db.Specialties.ToDictionaryAsync(s => s.Id, ct);
        var chosen = specialties.Values.Where(s => d.SpecialtyKeys.Contains(s.Key)).ToList();
        if (chosen.Count != d.SpecialtyKeys.Distinct().Count()) return ClinicErrors.SpecialtyNotFound;

        var name = ValidationRules.Text(d.NameEn, d.NameAr);
        var (title, bio) = (ValidationRules.Text(d.TitleEn, d.TitleAr), ValidationRules.Text(d.BioEn, d.BioAr));
        var fee = Money.Create(d.Fee).Value;
        Doctor? doctor;
        User user;
        EmailMessage? invitation = null;
        if (c.Id is null)
        {
            var email = Email.Create(c.Email).Value;
            if (await db.Users.AnyAsync(u => u.Email == email, ct)) return ClinicErrors.EmailTaken;
            (user, invitation) = staff.Add(email, name, UserRole.Doctor);
            var created = Doctor.Create(user.Id, name, title, bio, d.Years, fee);
            if (created.IsFailure) return created.Error;
            doctor = created.Value;
            db.Doctors.Add(doctor);
        }
        else
        {
            doctor = await db.Doctors.Include(x => x.Specialties).Include(x => x.Schedules).FirstOrDefaultAsync(x => x.Id == c.Id, ct);
            if (doctor is null) return ClinicErrors.DoctorNotFound;
            var updated = doctor.Update(name, title, bio, d.Years, fee);
            if (updated.IsFailure) return updated.Error;
            user = await db.Users.SingleAsync(u => u.Id == doctor.UserId, ct);
            user.Rename(name);
        }

        foreach (var removed in doctor.Specialties.Select(s => s.SpecialtyId).Except(chosen.Select(s => s.Id)).ToList()) doctor.RemoveSpecialty(removed);
        chosen.ForEach(doctor.AssignSpecialty);
        // A doctor who is turned off loses access at once, not only their place in the list.
        doctor.SetActive(d.IsActive);
        if (user.IsActive != d.IsActive) user.SetActive(d.IsActive);
        await db.SaveChangesAsync(ct);
        if (invitation is not null) emails.Enqueue(invitation);
        return DoctorDto.From(doctor, specialties);
    }
}

public sealed record AddScheduleCommand(Guid DoctorId, Guid BranchId, DayOfWeek Day, TimeOnly StartTime, TimeOnly EndTime, int SlotMinutes) : IRequest<Result<ScheduleDto>>;

public sealed class AddScheduleHandler(INabdDb db) : IRequestHandler<AddScheduleCommand, Result<ScheduleDto>>
{
    public async Task<Result<ScheduleDto>> Handle(AddScheduleCommand c, CancellationToken ct)
    {
        var doctor = await db.Doctors.Include(d => d.Schedules).FirstOrDefaultAsync(d => d.Id == c.DoctorId, ct);
        if (doctor is null) return ClinicErrors.DoctorNotFound;
        if (!await db.Branches.AnyAsync(b => b.Id == c.BranchId, ct)) return ClinicErrors.BranchNotFound;
        if (!Enum.IsDefined(c.Day)) return Error.Validation("schedule.day", "Choose a day of the week.");
        var added = doctor.AddSchedule(c.BranchId, c.Day, c.StartTime, c.EndTime, c.SlotMinutes);
        if (added.IsFailure) return added.Error;
        await db.SaveChangesAsync(ct);
        var s = added.Value;
        return new ScheduleDto(s.Id, s.BranchId, s.Day, s.StartTime, s.EndTime, s.SlotMinutes);
    }
}

/// <summary>Appointments that are already booked stay booked.</summary>
public sealed record RemoveScheduleCommand(Guid DoctorId, Guid ScheduleId) : IRequest<Result>;

public sealed class RemoveScheduleHandler(INabdDb db) : IRequestHandler<RemoveScheduleCommand, Result>
{
    public async Task<Result> Handle(RemoveScheduleCommand c, CancellationToken ct)
    {
        var doctor = await db.Doctors.Include(d => d.Schedules).FirstOrDefaultAsync(d => d.Id == c.DoctorId, ct);
        if (doctor is null) return ClinicErrors.DoctorNotFound;
        var removed = doctor.RemoveSchedule(c.ScheduleId);
        if (removed.IsSuccess) await db.SaveChangesAsync(ct);
        return removed;
    }
}

public sealed record UserListItem(Guid Id, string NameEn, string NameAr, string Email, UserRole Role, bool IsActive, bool IsEmailConfirmed, DateTime? LastLoginAt);

public sealed record ListUsersQuery(UserRole? Role, int PageNumber = 1) : IRequest<Result<Page<UserListItem>>>;

public sealed class ListUsersHandler(INabdDb db) : IRequestHandler<ListUsersQuery, Result<Page<UserListItem>>>
{
    public async Task<Result<Page<UserListItem>>> Handle(ListUsersQuery q, CancellationToken ct)
    {
        const int size = 50;
        var users = db.Users.Where(u => q.Role == null || u.Role == q.Role);
        var items = await users.OrderBy(u => u.CreatedAt).ThenBy(u => u.Id).Skip((Math.Clamp(q.PageNumber, 1, 10_000) - 1) * size).Take(size).AsNoTracking().ToListAsync(ct);
        return new Page<UserListItem>(
            [.. items.Select(u => new UserListItem(u.Id, u.DisplayName.En, u.DisplayName.Ar, u.Email.Value, u.Role, u.IsActive, u.IsEmailConfirmed, u.LastLoginAt))],
            await users.CountAsync(ct));
    }
}

public sealed record InviteAdminCommand(string Email, string? NameEn, string? NameAr) : IRequest<Result<Guid>>;

public sealed class InviteAdminValidator : AbstractValidator<InviteAdminCommand>
{
    public InviteAdminValidator()
    {
        this.RequireText("name", x => x.NameEn, x => x.NameAr, TextLength.Short);
        RuleFor(x => x.Email).Creates(Email.Create);
    }
}

public sealed class InviteAdminHandler(INabdDb db, StaffInvitations staff, IEmailQueue emails) : IRequestHandler<InviteAdminCommand, Result<Guid>>
{
    public async Task<Result<Guid>> Handle(InviteAdminCommand c, CancellationToken ct)
    {
        var email = Email.Create(c.Email).Value;
        if (await db.Users.AnyAsync(u => u.Email == email, ct)) return ClinicErrors.EmailTaken;
        var (user, invitation) = staff.Add(email, ValidationRules.Text(c.NameEn, c.NameAr), UserRole.Admin);
        await db.SaveChangesAsync(ct);
        emails.Enqueue(invitation);
        return user.Id;
    }
}

/// <summary>For patients and admins. Doctors are turned on and off with their doctor record, so the two always match.</summary>
public sealed record SetUserActiveCommand(Guid Id, bool IsActive) : IRequest<Result>;

public sealed class SetUserActiveHandler(INabdDb db, ICurrentUser current) : IRequestHandler<SetUserActiveCommand, Result>
{
    public async Task<Result> Handle(SetUserActiveCommand c, CancellationToken ct)
    {
        if (c.Id == current.UserId) return Error.Conflict("user.self", "You cannot turn off your own account.");
        var user = await db.Users.FirstOrDefaultAsync(u => u.Id == c.Id, ct);
        if (user is null) return Error.NotFound("user.not_found", "User not found.");
        if (user.Role == UserRole.Doctor) return Error.Conflict("user.is_doctor", "Change this on the doctor's page.");
        if (user.Role == UserRole.PlatformAdmin && current.Role != UserRole.PlatformAdmin)
            return Error.Forbidden("user.platform_admin", "Only a platform admin can change this account.");
        user.SetActive(c.IsActive);
        await db.SaveChangesAsync(ct);
        return Result.Success();
    }
}
