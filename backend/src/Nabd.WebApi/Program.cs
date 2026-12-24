using System.Text.Json;
using System.Text.Json.Serialization;
using System.Net;
using System.Threading.RateLimiting;
using Microsoft.AspNetCore.Diagnostics.HealthChecks;
using Microsoft.AspNetCore.HttpOverrides;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.Extensions.Options;
using Microsoft.OpenApi.Models;
using Nabd.Application;
using Nabd.Application.Live;
using Nabd.Domain.Common;
using Nabd.Infrastructure;
using Nabd.Infrastructure.Ai;
using Nabd.Infrastructure.Payments;
using Nabd.Infrastructure.Persistence;
using Nabd.Infrastructure.Security;
using Nabd.WebApi;

var builder = WebApplication.CreateBuilder(args);
var services = builder.Services;

// JSON requests are small. Uploads raise this limit on their own endpoints.
builder.WebHost.ConfigureKestrel(o => o.Limits.MaxRequestBodySize = builder.Configuration.GetValue("Limits:MaxRequestBodyBytes", 2L * 1024 * 1024));

// Behind a reverse proxy, the visitor's address comes from X-Forwarded-For, but only from the proxies listed here.
services.Configure<ForwardedHeadersOptions>(o =>
{
    o.ForwardedHeaders = ForwardedHeaders.XForwardedFor | ForwardedHeaders.XForwardedProto;
    foreach (var proxy in builder.Configuration.GetSection("ForwardedHeaders:KnownProxies").Get<string[]>() ?? [])
        o.KnownProxies.Add(IPAddress.Parse(proxy));
});

services.AddApplication();
services.AddInfrastructure(builder.Configuration, builder.Environment.IsDevelopment());
services.AddHttpContextAccessor();
services.AddScoped<ICurrentUser, CurrentUser>();
services.AddAuthorization(Policies.Configure);
services.AddProblemDetails();
services.AddExceptionHandler<ExceptionHandler>();
services.AddHealthChecks().AddDbContextCheck<NabdDbContext>();
services.Configure<RouteHandlerOptions>(o => o.ThrowOnBadRequest = true);

// Enums are snake case in JSON. Numbers are refused, so an unknown value cannot slip in.
var enums = new JsonStringEnumConverter(JsonNamingPolicy.SnakeCaseLower, allowIntegerValues: false);
services.ConfigureHttpJsonOptions(o =>
{
    o.SerializerOptions.Converters.Add(enums);
    o.SerializerOptions.Converters.Add(new ShortTimeConverter());
});
services.Configure<Microsoft.AspNetCore.Mvc.JsonOptions>(o => o.JsonSerializerOptions.Converters.Add(enums));

// Connections end with the access token, so someone who lost access stops hearing updates within minutes.
services.AddSignalR().AddJsonProtocol(o => o.PayloadSerializerOptions.Converters.Add(enums));
services.AddSingleton<ILiveUpdates, LiveUpdates>();

services.AddCors(o => o.AddDefaultPolicy(p => p
    .WithOrigins(builder.Configuration.GetSection("Cors:AllowedOrigins").Get<string[]>() ?? [])
    .AllowAnyHeader().AllowAnyMethod().AllowCredentials()));

services.AddRateLimiter(o =>
{
    // A ceiling for every request, per person when signed in and per address otherwise. Health checks are never limited.
    var everyPerMinute = builder.Configuration.GetValue("RateLimit:PerMinute", 300);
    o.GlobalLimiter = PartitionedRateLimiter.Create<HttpContext, string>(http => http.Request.Path.StartsWithSegments("/health")
        ? RateLimitPartition.GetNoLimiter("health")
        : RateLimitPartition.GetFixedWindowLimiter(
            http.User.FindFirst(NabdClaims.UserId)?.Value ?? http.Connection.RemoteIpAddress?.ToString() ?? "unknown",
            _ => new FixedWindowRateLimiterOptions { PermitLimit = everyPerMinute, Window = TimeSpan.FromMinutes(1) }));

    var perMinute = builder.Configuration.GetValue("RateLimit:AuthPerMinute", 30);
    o.AddPolicy(AuthEndpoints.RateLimit, http => RateLimitPartition.GetFixedWindowLimiter(
        http.Connection.RemoteIpAddress?.ToString() ?? "unknown",
        _ => new FixedWindowRateLimiterOptions { PermitLimit = perMinute, Window = TimeSpan.FromMinutes(1) }));
    // Per person, because every chat message can cost an AI call. It is far above what anyone types.
    var chatPerMinute = builder.Configuration.GetValue("RateLimit:ChatPerMinute", 30);
    o.AddPolicy(ConversationEndpoints.RateLimit, http => RateLimitPartition.GetFixedWindowLimiter(
        http.User.FindFirst(NabdClaims.UserId)?.Value ?? "unknown",
        _ => new FixedWindowRateLimiterOptions { PermitLimit = chatPerMinute, Window = TimeSpan.FromMinutes(1) }));
    o.OnRejected = async (context, _) =>
    {
        context.HttpContext.Response.Headers.RetryAfter = "60";
        await Error.TooManyRequests("rate_limit", "Too many requests. Wait a minute and try again.").ToProblem().ExecuteAsync(context.HttpContext);
    };
});

services.AddEndpointsApiExplorer();
services.AddSwaggerGen(o =>
{
    o.SwaggerDoc("v1", new() { Title = "NABD API", Version = "v1" });
    var bearer = new OpenApiSecurityScheme
    {
        Type = SecuritySchemeType.Http, Scheme = "bearer", BearerFormat = "JWT",
        Description = "Paste the accessToken from /api/auth/login.",
        Reference = new() { Type = ReferenceType.SecurityScheme, Id = "Bearer" },
    };
    o.AddSecurityDefinition("Bearer", bearer);
    o.AddSecurityRequirement(new() { [bearer] = [] });
});

var app = builder.Build();

if (args is ["seed", var adminEmail])
{
    var email = Email.Create(adminEmail);
    if (email.IsFailure)
    {
        Console.Error.WriteLine(email.Error.Message);
        return 1;
    }

    if (await FirstClinic.CreateAsync(app.Services, email.Value, default))
    {
        Console.WriteLine($"Created the clinic \"{FirstClinic.Slug}\". Start the API and use forgot-password with this email to set the admin's password.");
        return 0;
    }

    var added = await FirstClinic.AddMissingAsync(app.Services, default);
    Console.WriteLine($"The clinic \"{FirstClinic.Slug}\" already exists. Added {added.Exercises} missing default exercises and {added.Specialties} missing specialties.");
    return 0;
}

if (args is ["demo"])
{
    try
    {
        Console.WriteLine(await DemoData.AddAsync(app.Services, builder.Configuration["Demo:Password"], default)
            ? "Added the demo data. Sign in as patient@nabd.test, sara@nabd.test, mariam@nabd.test or admin@nabd.test with your Demo:Password."
            : "The demo data is already there. Nothing was changed.");
        return 0;
    }
    catch (InvalidOperationException e)
    {
        Console.Error.WriteLine(e.Message);
        return 1;
    }
}

app.UseForwardedHeaders();
app.UseMiddleware<SecurityHeaders>();
app.UseExceptionHandler();
app.UseStatusCodePages();
if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI();
}
else
{
    app.UseHsts();
    app.UseHttpsRedirection();
}

app.UseRouting();
app.UseCors();
app.UseAuthentication();
app.UseRateLimiter();
app.UseMiddleware<ClinicMiddleware>();
app.UseAuthorization();

// Live: the process answers. Ready (/health): it can also reach the database.
app.MapHealthChecks("/health/live", new HealthCheckOptions { Predicate = _ => false }).AllowAnonymous();
app.MapHealthChecks("/health").AllowAnonymous();
var api = app.MapGroup("/api");
api.MapAuth();
api.MapClinic();
api.MapAdmin();
api.MapBooking();
api.MapPayments();
api.MapConversations();
api.MapRecords();
api.MapPhysio();
api.MapMessages();
app.MapHub<QueueHub>("/hubs/queue", o => o.CloseOnAuthenticationExpiration = true);
app.MapHub<NotificationsHub>("/hubs/notifications", o => o.CloseOnAuthenticationExpiration = true);
app.MapHub<ConversationsHub>("/hubs/conversations", o => o.CloseOnAuthenticationExpiration = true);
app.MapHub<ChatHub>("/hubs/chat", o => o.CloseOnAuthenticationExpiration = true);

if (app.Services.GetRequiredService<IOptions<PaymobSettings>>().Value is { IsConfigured: false })
    app.Logger.LogWarning("Paymob is not set up, so patients can only book free visits.");
if (app.Services.GetRequiredService<IOptions<N8nSettings>>().Value is { IsConfigured: false })
    app.Logger.LogWarning("n8n is not set up, so AI chat stores messages and finds emergencies but does not answer.");

app.Run();
return 0;

/// <summary>Visible to the tests.</summary>
public partial class Program;
