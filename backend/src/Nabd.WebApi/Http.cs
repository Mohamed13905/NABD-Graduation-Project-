using System.Globalization;
using System.Security.Claims;
using System.Text.Json;
using System.Text.Json.Serialization;
using FluentValidation;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Diagnostics;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;
using Nabd.Application;
using Nabd.Domain.Common;
using Nabd.Domain.Identity;
using Nabd.Infrastructure.Persistence;
using Nabd.Infrastructure.Security;

namespace Nabd.WebApi;

/// <summary>Turns results into responses. Failures are RFC 7807 ProblemDetails with a stable "code".</summary>
internal static class ResultExtensions
{
    public static IResult ToHttp<T>(this Result<T> result) => result.IsSuccess ? Results.Ok(result.Value) : result.Error.ToProblem();
    public static IResult ToHttp(this Result result) => result.IsSuccess ? Results.NoContent() : result.Error.ToProblem();

    public static IResult ToProblem(this Error error) => Results.Problem(
        detail: error.Message,
        statusCode: error.Type switch
        {
            ErrorType.Validation => 400,
            ErrorType.Unauthorized => 401,
            ErrorType.Forbidden => 403,
            ErrorType.NotFound => 404,
            ErrorType.Conflict => 409,
            ErrorType.TooManyRequests => 429,
            ErrorType.Unavailable => 503,
            _ => 500,
        },
        extensions: new Dictionary<string, object?> { ["code"] = error.Code });
}

/// <summary>
/// The API only returns data and files, never pages, so browsers may not run, frame or sniff anything from it.
/// Swagger, which exists only in Development, is a page and keeps its scripts.
/// </summary>
internal sealed class SecurityHeaders(RequestDelegate next)
{
    public Task InvokeAsync(HttpContext http)
    {
        var headers = http.Response.Headers;
        headers.XContentTypeOptions = "nosniff";
        headers.XFrameOptions = "DENY";
        headers["Referrer-Policy"] = "no-referrer";
        if (!http.Request.Path.StartsWithSegments("/swagger"))
            headers.ContentSecurityPolicy = "default-src 'none'; frame-ancestors 'none'";
        return next(http);
    }
}

/// <summary>Handles what handlers do not expect. Unknown errors are logged and never described to the caller.</summary>
internal sealed class ExceptionHandler(IProblemDetailsService problems, ILogger<ExceptionHandler> logger) : IExceptionHandler
{
    public async ValueTask<bool> TryHandleAsync(HttpContext http, Exception exception, CancellationToken ct)
    {
        if (exception is OperationCanceledException && http.RequestAborted.IsCancellationRequested) return true;
        ProblemDetails details = exception switch
        {
            ValidationException e => new HttpValidationProblemDetails(e.Errors.GroupBy(f => FieldName(f.PropertyName)).ToDictionary(g => g.Key, g => g.Select(f => f.ErrorMessage).Distinct().ToArray()))
            {
                Status = 400, Detail = "Check the highlighted fields.", Extensions = { ["code"] = "validation" },
            },
            BadHttpRequestException e => new ProblemDetails { Status = e.StatusCode, Detail = "The request is not valid.", Extensions = { ["code"] = "request.invalid" } },
            DbUpdateConcurrencyException => new ProblemDetails { Status = 409, Detail = "Someone else changed this first. Reload and try again.", Extensions = { ["code"] = "conflict.stale" } },
            DbUpdateException { InnerException: SqlException { Number: 2601 or 2627 } } => new ProblemDetails { Status = 409, Detail = "This already exists.", Extensions = { ["code"] = "conflict.duplicate" } },
            _ => new ProblemDetails { Status = 500, Detail = "Something went wrong. Try again.", Extensions = { ["code"] = "unexpected" } },
        };
        if (details.Status == 500) logger.LogError(exception, "Unexpected error on {Method} {Path}.", http.Request.Method, http.Request.Path);
        http.Response.StatusCode = details.Status!.Value;
        return await problems.TryWriteAsync(new() { HttpContext = http, ProblemDetails = details });
    }

    /// <summary>"Details.NameEn" becomes "nameEn", as in the request body.</summary>
    private static string FieldName(string path) => JsonNamingPolicy.CamelCase.ConvertName(path[(path.LastIndexOf('.') + 1)..]);
}

/// <summary>Reads and writes times as 09:30, the form a browser's time field uses.</summary>
internal sealed class ShortTimeConverter : JsonConverter<TimeOnly>
{
    public override TimeOnly Read(ref Utf8JsonReader reader, Type type, JsonSerializerOptions options) =>
        TimeOnly.TryParseExact(reader.GetString(), ["HH:mm", "HH:mm:ss"], CultureInfo.InvariantCulture, DateTimeStyles.None, out var time)
            ? time : throw new JsonException("Write the time as HH:mm.");

    public override void Write(Utf8JsonWriter writer, TimeOnly value, JsonSerializerOptions options) =>
        writer.WriteStringValue(value.ToString("HH:mm", CultureInfo.InvariantCulture));
}

internal sealed class CurrentUser(IHttpContextAccessor accessor) : ICurrentUser
{
    private ClaimsPrincipal? Principal => accessor.HttpContext?.User;

    public bool IsSignedIn => Principal?.Identity?.IsAuthenticated == true;
    public Guid UserId => Guid.Parse(Claim(NabdClaims.UserId));
    public UserRole Role => Enum.Parse<UserRole>(Claim(NabdClaims.Role));

    private string Claim(string type) => Principal?.FindFirst(type)?.Value ?? throw new InvalidOperationException("Nobody is signed in.");
}

/// <summary>
/// Chooses the clinic for visitors who are not signed in, from the X-NABD-Clinic header or the default in the settings.
/// For signed-in users the access token has already decided, and the header is ignored.
/// </summary>
internal sealed class ClinicMiddleware(RequestDelegate next, IConfiguration configuration)
{
    public const string Header = "X-NABD-Clinic";

    public async Task InvokeAsync(HttpContext http, TenantContext tenant, NabdDbContext db)
    {
        if (tenant.TenantId is null && http.Request.Path.StartsWithSegments("/api") && http.GetEndpoint()?.Metadata.GetMetadata<FindsItsOwnClinic>() is null)
        {
            var slug = http.Request.Headers[Header].ToString() is { Length: > 0 } header ? header : configuration["Clinic:DefaultSlug"];
            var id = slug is null ? null : await db.Tenants.Where(t => t.Slug == slug && t.IsActive).Select(t => (Guid?)t.Id).FirstOrDefaultAsync(http.RequestAborted);
            if (id is null)
            {
                await Error.NotFound("clinic.not_found", "This clinic does not exist or is not active.").ToProblem().ExecuteAsync(http);
                return;
            }

            tenant.Set(id.Value);
        }

        await next(http);
    }
}

/// <summary>For calls from other systems, such as payment callbacks, where the data itself shows which clinic it belongs to.</summary>
internal sealed class FindsItsOwnClinic;

internal static class Policies
{
    public const string Patient = nameof(Patient);
    public const string Doctor = nameof(Doctor);
    public const string Admin = nameof(Admin);
    public const string Staff = nameof(Staff);

    /// <summary>Patients and doctors, for medical records.</summary>
    public const string Care = nameof(Care);
    public const string PlatformAdmin = nameof(PlatformAdmin);

    /// <summary>Everything needs a signed-in user unless an endpoint says otherwise.</summary>
    public static void Configure(AuthorizationOptions options)
    {
        options.FallbackPolicy = options.DefaultPolicy;
        options.AddPolicy(Patient, p => p.RequireRole(nameof(UserRole.Patient)));
        options.AddPolicy(Doctor, p => p.RequireRole(nameof(UserRole.Doctor)));
        options.AddPolicy(Admin, p => p.RequireRole(nameof(UserRole.Admin), nameof(UserRole.PlatformAdmin)));
        options.AddPolicy(Staff, p => p.RequireRole(nameof(UserRole.Doctor), nameof(UserRole.Admin), nameof(UserRole.PlatformAdmin)));
        options.AddPolicy(Care, p => p.RequireRole(nameof(UserRole.Patient), nameof(UserRole.Doctor)));
        options.AddPolicy(PlatformAdmin, p => p.RequireRole(nameof(UserRole.PlatformAdmin)));
    }
}
