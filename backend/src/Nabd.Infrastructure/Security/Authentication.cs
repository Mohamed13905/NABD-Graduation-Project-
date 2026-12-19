using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;
using Microsoft.IdentityModel.Tokens;
using Nabd.Application;
using Nabd.Infrastructure.Persistence;

namespace Nabd.Infrastructure.Security;

/// <summary>
/// Accepts an access token only while its user and clinic are active and the password has not changed since.
/// The check costs one query per request, and means that turning an account off works at once.
/// </summary>
internal sealed class ConfigureJwtBearer(IOptions<JwtSettings> settings) : IConfigureNamedOptions<JwtBearerOptions>
{
    public void Configure(JwtBearerOptions options) => Configure(JwtBearerDefaults.AuthenticationScheme, options);

    public void Configure(string? name, JwtBearerOptions options)
    {
        options.MapInboundClaims = false;
        options.TokenValidationParameters = new TokenValidationParameters
        {
            ValidIssuer = settings.Value.Issuer,
            ValidAudience = settings.Value.Audience,
            IssuerSigningKey = settings.Value.Key,
            ValidAlgorithms = [SecurityAlgorithms.HmacSha256],
            NameClaimType = NabdClaims.UserId,
            RoleClaimType = NabdClaims.Role,
            ClockSkew = TimeSpan.FromSeconds(30),
        };
        options.Events = new JwtBearerEvents
        {
            OnMessageReceived = context =>
            {
                // Browsers cannot set headers on a WebSocket, so SignalR sends the token in the query. Only hubs accept that.
                if (context.HttpContext.Request.Path.StartsWithSegments("/hubs") && context.Request.Query["access_token"].ToString() is { Length: > 0 } token)
                    context.Token = token;
                return Task.CompletedTask;
            },
            OnTokenValidated = ValidateAsync,
        };
    }

    private static async Task ValidateAsync(TokenValidatedContext context)
    {
        var services = context.HttpContext.RequestServices;
        if (!Guid.TryParse(context.Principal?.FindFirst(NabdClaims.UserId)?.Value, out var userId)
            || !Guid.TryParse(context.Principal.FindFirst(NabdClaims.Tenant)?.Value, out var tenantId)
            || !Guid.TryParse(context.Principal.FindFirst(NabdClaims.Stamp)?.Value, out var stamp))
        {
            context.Fail("The token is incomplete.");
            return;
        }

        // The clinic is not set yet, so this query names it itself.
        var db = services.GetRequiredService<NabdDbContext>();
        var valid = await db.Users.IgnoreQueryFilters().AnyAsync(
            u => u.Id == userId && u.TenantId == tenantId && u.SecurityStamp == stamp && u.IsActive && db.Tenants.Any(t => t.Id == tenantId && t.IsActive),
            context.HttpContext.RequestAborted);
        if (valid) services.GetRequiredService<TenantContext>().Set(tenantId);
        else context.Fail("The session has ended.");
    }
}
