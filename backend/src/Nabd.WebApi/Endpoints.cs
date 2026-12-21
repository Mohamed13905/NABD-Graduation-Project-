using System.Text.Json;
using MediatR;
using Nabd.Application.Access;
using Nabd.Application.Auth;
using Nabd.Application.Clinics;
using Nabd.Domain.Common;
using Nabd.Domain.Identity;

namespace Nabd.WebApi;

/// <summary>What the browser gets after signing in. The refresh token is only in the cookie.</summary>
public sealed record SessionResponse(string AccessToken, DateTime ExpiresAt, Me User);

public sealed record EmailRequest(string Email);
public sealed record ActiveRequest(bool IsActive);
public sealed record NewSpecialtyRequest(string Key, SpecialtyDetails Details);
public sealed record NewDoctorRequest(string Email, DoctorDetails Details);
public sealed record ScheduleRequest(Guid BranchId, DayOfWeek Day, TimeOnly StartTime, TimeOnly EndTime, int SlotMinutes);

internal static class AuthEndpoints
{
    public const string RateLimit = "auth";
    private const string Cookie = "nabd_refresh";

    public static void MapAuth(this IEndpointRouteBuilder api)
    {
        var auth = api.MapGroup("/auth").WithTags("Auth").AllowAnonymous().RequireRateLimiting(RateLimit);
        auth.MapPost("/register", async (RegisterCommand c, ISender s, CancellationToken ct) => (await s.Send(c, ct)).ToHttp()).Produces<Challenge>();
        auth.MapPost("/verify-otp", async (VerifyEmailCommand c, ISender s, HttpContext http, CancellationToken ct) => (await s.Send(c, ct)).SignIn(http)).Produces<SessionResponse>();
        auth.MapPost("/resend-otp", async (ResendCodeCommand c, ISender s, CancellationToken ct) => (await s.Send(c, ct)).ToHttp());
        auth.MapPost("/login", async (LoginCommand c, ISender s, HttpContext http, CancellationToken ct) => (await s.Send(c, ct)).SignIn(http)).Produces<SessionResponse>();
        auth.MapPost("/login-code", async (EmailRequest r, ISender s, CancellationToken ct) => (await s.Send(new RequestCodeCommand(r.Email, OtpPurpose.Login), ct)).ToHttp()).Produces<Challenge>();
        auth.MapPost("/login-code/verify", async (CodeLoginCommand c, ISender s, HttpContext http, CancellationToken ct) => (await s.Send(c, ct)).SignIn(http)).Produces<SessionResponse>();
        auth.MapPost("/forgot-password", async (EmailRequest r, ISender s, CancellationToken ct) => (await s.Send(new RequestCodeCommand(r.Email, OtpPurpose.PasswordReset), ct)).ToHttp()).Produces<Challenge>();
        auth.MapPost("/reset-password", async (ResetPasswordCommand c, ISender s, CancellationToken ct) => (await s.Send(c, ct)).ToHttp());
        auth.MapPost("/refresh", async (ISender s, HttpContext http, CancellationToken ct) =>
        {
            var result = await s.Send(new RefreshCommand(http.Request.Cookies[Cookie]), ct);
            if (result is { IsFailure: true, Error.Type: ErrorType.Unauthorized }) http.Response.Cookies.Delete(Cookie, Options(null));
            return result.SignIn(http);
        }).Produces<SessionResponse>();
        auth.MapPost("/logout", async (ISender s, HttpContext http, CancellationToken ct) =>
        {
            var result = await s.Send(new LogoutCommand(http.Request.Cookies[Cookie]), ct);
            http.Response.Cookies.Delete(Cookie, Options(null));
            return result.ToHttp();
        });
    }

    private static IResult SignIn(this Result<Session> result, HttpContext http)
    {
        if (result.IsFailure) return result.Error.ToProblem();
        var session = result.Value;
        http.Response.Cookies.Append(Cookie, session.Refresh.Value, Options(session.Refresh.ExpiresAt));
        http.Response.Headers.CacheControl = "no-store";
        return Results.Ok(new SessionResponse(session.Access.Value, session.Access.ExpiresAt, session.User));
    }

    private static CookieOptions Options(DateTime? expires) => new()
    {
        HttpOnly = true, Secure = true, SameSite = SameSiteMode.Strict, Path = "/api/auth", IsEssential = true, Expires = expires,
    };
}

internal static class ClinicEndpoints
{
    /// <summary>The same snake case names as in JSON.</summary>
    private static readonly Dictionary<string, UserRole> RoleNames = Enum.GetValues<UserRole>().ToDictionary(r => JsonNamingPolicy.SnakeCaseLower.ConvertName(r.ToString()));

    public static void MapClinic(this IEndpointRouteBuilder api)
    {
        var open = api.MapGroup("").WithTags("Clinic").AllowAnonymous();
        open.MapGet("/clinic", async (ISender s, CancellationToken ct) => (await s.Send(new GetClinicQuery(), ct)).ToHttp()).Produces<ClinicDto>();
        open.MapGet("/specialties", async (ISender s, CancellationToken ct) => (await s.Send(new ListSpecialtiesQuery(), ct)).ToHttp()).Produces<SpecialtyDto[]>();
        open.MapGet("/branches", async (ISender s, CancellationToken ct) => (await s.Send(new ListBranchesQuery(false), ct)).ToHttp()).Produces<BranchDto[]>();
        open.MapGet("/doctors", async (string? specialtyKey, ISender s, CancellationToken ct) => (await s.Send(new ListDoctorsQuery(specialtyKey, false), ct)).ToHttp()).Produces<DoctorDto[]>();

        var me = api.MapGroup("").WithTags("Account").RequireAuthorization();
        me.MapGet("/me", async (ISender s, CancellationToken ct) => (await s.Send(new GetMeQuery(), ct)).ToHttp()).Produces<Me>();
        me.MapGet("/profile", async (ISender s, CancellationToken ct) => (await s.Send(new GetProfileQuery(), ct)).ToHttp()).RequireAuthorization(Policies.Patient).Produces<PatientDto>();
        me.MapPut("/profile", async (UpdateProfileCommand c, ISender s, CancellationToken ct) => (await s.Send(c, ct)).ToHttp()).RequireAuthorization(Policies.Patient).Produces<PatientDto>();

        var patients = api.MapGroup("/patients").WithTags("Patients").RequireAuthorization(Policies.Doctor);
        patients.MapGet("", async (string? search, int? page, ISender s, CancellationToken ct) => (await s.Send(new ListPatientsQuery(search, page ?? 1), ct)).ToHttp()).Produces<Page<PatientListItem>>();
        patients.MapGet("/{id:guid}", async (Guid id, ISender s, CancellationToken ct) => (await s.Send(new GetPatientQuery(id), ct)).ToHttp()).Produces<PatientDto>();
    }

    public static void MapAdmin(this IEndpointRouteBuilder api)
    {
        var admin = api.MapGroup("/admin").WithTags("Admin").RequireAuthorization(Policies.Admin);
        admin.MapPut("/clinic", async (UpdateClinicCommand c, ISender s, CancellationToken ct) => (await s.Send(c, ct)).ToHttp()).Produces<ClinicDto>();
        admin.MapGet("/power-bi", async (ISender s, CancellationToken ct) => (await s.Send(new GetPowerBiQuery(), ct)).ToHttp()).Produces<PowerBiDto>();
        admin.MapGet("/stats", async (DateOnly from, DateOnly to, ISender s, CancellationToken ct) => (await s.Send(new GetStatsQuery(from, to), ct)).ToHttp()).Produces<DayStatsDto[]>();
        admin.MapPut("/power-bi", async (SetPowerBiCommand c, ISender s, CancellationToken ct) => (await s.Send(c, ct)).ToHttp()).Produces<PowerBiDto>();

        admin.MapGet("/specialties", async (ISender s, CancellationToken ct) => (await s.Send(new ListAllSpecialtiesQuery(), ct)).ToHttp()).Produces<AdminSpecialtyDto[]>();
        admin.MapPost("/specialties", async (NewSpecialtyRequest r, ISender s, CancellationToken ct) => (await s.Send(new SaveSpecialtyCommand(r.Key, r.Details, MustExist: false), ct)).ToHttp()).Produces<AdminSpecialtyDto>();
        admin.MapPut("/specialties/{key}", async (string key, SpecialtyDetails d, ISender s, CancellationToken ct) => (await s.Send(new SaveSpecialtyCommand(key, d, MustExist: true), ct)).ToHttp()).Produces<AdminSpecialtyDto>();

        admin.MapGet("/branches", async (ISender s, CancellationToken ct) => (await s.Send(new ListBranchesQuery(true), ct)).ToHttp()).Produces<BranchDto[]>();
        admin.MapPost("/branches", async (BranchDetails d, ISender s, CancellationToken ct) => (await s.Send(new SaveBranchCommand(null, d), ct)).ToHttp()).Produces<BranchDto>();
        admin.MapPut("/branches/{id:guid}", async (Guid id, BranchDetails d, ISender s, CancellationToken ct) => (await s.Send(new SaveBranchCommand(id, d), ct)).ToHttp()).Produces<BranchDto>();

        admin.MapGet("/doctors", async (string? specialtyKey, ISender s, CancellationToken ct) => (await s.Send(new ListDoctorsQuery(specialtyKey, true), ct)).ToHttp()).Produces<DoctorDto[]>();
        admin.MapPost("/doctors", async (NewDoctorRequest r, ISender s, CancellationToken ct) => (await s.Send(new SaveDoctorCommand(null, r.Email, r.Details), ct)).ToHttp()).Produces<DoctorDto>();
        admin.MapPut("/doctors/{id:guid}", async (Guid id, DoctorDetails d, ISender s, CancellationToken ct) => (await s.Send(new SaveDoctorCommand(id, null, d), ct)).ToHttp()).Produces<DoctorDto>();
        admin.MapPost("/doctors/{id:guid}/schedules", async (Guid id, ScheduleRequest r, ISender s, CancellationToken ct) =>
            (await s.Send(new AddScheduleCommand(id, r.BranchId, r.Day, r.StartTime, r.EndTime, r.SlotMinutes), ct)).ToHttp()).Produces<ScheduleDto>();
        admin.MapDelete("/doctors/{id:guid}/schedules/{scheduleId:guid}", async (Guid id, Guid scheduleId, ISender s, CancellationToken ct) => (await s.Send(new RemoveScheduleCommand(id, scheduleId), ct)).ToHttp());

        admin.MapGet("/users", async (string? role, int? page, ISender s, CancellationToken ct) =>
            role is null || RoleNames.ContainsKey(role)
                ? (await s.Send(new ListUsersQuery(role is null ? null : RoleNames[role], page ?? 1), ct)).ToHttp()
                : Error.Validation("user.role", $"Use one of: {string.Join(", ", RoleNames.Keys)}.").ToProblem()).Produces<Page<UserListItem>>();
        admin.MapPost("/admins", async (InviteAdminCommand c, ISender s, CancellationToken ct) => (await s.Send(c, ct)).ToHttp()).Produces<Guid>();
        admin.MapPut("/users/{id:guid}/active", async (Guid id, ActiveRequest r, ISender s, CancellationToken ct) => (await s.Send(new SetUserActiveCommand(id, r.IsActive), ct)).ToHttp());

        var platform = api.MapGroup("/platform/clinics").WithTags("Platform").RequireAuthorization(Policies.PlatformAdmin);
        platform.MapGet("", async (ISender s, CancellationToken ct) => (await s.Send(new ListClinicsQuery(), ct)).ToHttp()).Produces<ClinicListItem[]>();
        platform.MapPost("", async (CreateClinicCommand c, ISender s, CancellationToken ct) => (await s.Send(c, ct)).ToHttp()).Produces<ClinicListItem>();
        platform.MapPut("/{id:guid}/active", async (Guid id, ActiveRequest r, ISender s, CancellationToken ct) => (await s.Send(new SetClinicActiveCommand(id, r.IsActive), ct)).ToHttp());
    }
}
