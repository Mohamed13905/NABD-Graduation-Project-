using MediatR;
using Microsoft.EntityFrameworkCore;
using Nabd.Domain.Appointments;
using Nabd.Domain.Catalogue;
using Nabd.Domain.Common;
using Nabd.Domain.Identity;

namespace Nabd.Application.Auth;

/// <summary>The signed-in user, with what the frontend needs to choose menus. The server checks access again on every request.</summary>
public sealed record Me(
    Guid Id, string NameEn, string NameAr, string Email, UserRole Role, Guid? PatientId, Guid? DoctorId,
    IReadOnlyCollection<string> SpecialtyKeys, bool CanUsePhysicalTherapy)
{
    public static async Task<Me> ForAsync(User user, INabdDb db, CancellationToken ct)
    {
        Guid? patientId = null, doctorId = null;
        string[] keys = [];
        var physio = false;
        if (user.Role == UserRole.Patient)
        {
            patientId = await db.Patients.Where(p => p.UserId == user.Id).Select(p => (Guid?)p.Id).FirstOrDefaultAsync(ct);
            physio = await PhysioPatients(db).AnyAsync(id => id == patientId, ct);
        }
        else if (user.Role == UserRole.Doctor)
        {
            doctorId = await db.Doctors.Where(d => d.UserId == user.Id).Select(d => (Guid?)d.Id).FirstOrDefaultAsync(ct);
            var specialties = await db.Specialties
                .Where(s => db.Doctors.Any(d => d.Id == doctorId && d.Specialties.Any(x => x.SpecialtyId == s.Id)))
                .Select(s => new { s.Key, s.Module }).ToListAsync(ct);
            keys = [.. specialties.Select(s => s.Key).Order()];
            physio = specialties.Any(s => s.Module == SpecialtyModule.PhysicalTherapy);
        }

        return new(user.Id, user.DisplayName.En, user.DisplayName.Ar, user.Email.Value, user.Role, patientId, doctorId, keys, physio);
    }

    /// <summary>Patients with a confirmed or completed physical therapy visit.</summary>
    internal static IQueryable<Guid> PhysioPatients(INabdDb db) =>
        from a in db.Appointments
        join s in db.Specialties on a.SpecialtyId equals s.Id
        where s.Module == SpecialtyModule.PhysicalTherapy && (a.Status == AppointmentStatus.Confirmed || a.Status == AppointmentStatus.Completed)
        select a.PatientId;
}

public sealed record GetMeQuery : IRequest<Result<Me>>;

public sealed class GetMeHandler(INabdDb db, ICurrentUser current) : IRequestHandler<GetMeQuery, Result<Me>>
{
    public async Task<Result<Me>> Handle(GetMeQuery q, CancellationToken ct) =>
        await Me.ForAsync(await db.Users.SingleAsync(u => u.Id == current.UserId, ct), db, ct);
}
