using System.Collections.Concurrent;
using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.RegularExpressions;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Microsoft.Extensions.Logging;
using Nabd.Application;
using Nabd.Application.Conversations;
using Nabd.Application.Payments;
using Nabd.Domain.Common;
using Nabd.Infrastructure.Ai;
using Nabd.Infrastructure.Payments;
using Nabd.Infrastructure.Persistence;

namespace Nabd.WebApi.Tests;

/// <summary>Runs the real API on a temporary SQL Server database. Only the clock, the outgoing emails, Paymob's servers and n8n are replaced.</summary>
public sealed partial class ApiFixture : WebApplicationFactory<Program>, IAsyncLifetime
{
    public const string Password = "Correct-horse-1";
    private const string PlatformEmail = "platform@example.com";

    /// <summary>A new database name on the local SQL Express, or on NABD_TEST_SQL_SERVER. With NABD_TEST_SQL_USER and NABD_TEST_SQL_PASSWORD it signs in with them, as on Linux.</summary>
    public static string NewConnection()
    {
        var builder = new SqlConnectionStringBuilder
        {
            DataSource = Environment.GetEnvironmentVariable("NABD_TEST_SQL_SERVER") ?? @".\SQLEXPRESS",
            InitialCatalog = $"NabdTest_{Guid.NewGuid():N}",
            TrustServerCertificate = true,
        };
        if (Environment.GetEnvironmentVariable("NABD_TEST_SQL_USER") is { Length: > 0 } user)
            (builder.UserID, builder.Password) = (user, Environment.GetEnvironmentVariable("NABD_TEST_SQL_PASSWORD") ?? "");
        else
            builder.IntegratedSecurity = true;
        return builder.ConnectionString;
    }

    private readonly string _connection = NewConnection();
    private readonly string _uploads = Path.Combine(Path.GetTempPath(), $"NabdTest_{Guid.NewGuid():N}");

    internal TestClock Clock { get; } = new();
    internal CapturedEmails Emails { get; } = new();
    internal FakePaymob Paymob { get; } = new();
    internal FakeN8n N8n { get; } = new();
    internal CapturedLogs Logs { get; } = new();
    public ApiClient Platform { get; private set; } = null!;

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment("Development");
        builder.UseSetting("ConnectionStrings:Nabd", _connection);
        builder.UseSetting("Jwt:SigningKey", Guid.NewGuid().ToString("N"));
        builder.UseSetting("RateLimit:AuthPerMinute", "100000");
        builder.UseSetting("RateLimit:PerMinute", "100000");
        // Everything from Information up, in every category: stricter than any real configuration.
        builder.ConfigureLogging(l => l.AddProvider(Logs).AddFilter<CapturedLogs>(null, LogLevel.Information));
        builder.UseSetting("Paymob:SecretKey", "egy_sk_test");
        builder.UseSetting("Paymob:PublicKey", "egy_pk_test");
        builder.UseSetting("Paymob:HmacSecret", FakePaymob.HmacSecret);
        builder.UseSetting("Paymob:CallbackUrl", "https://example.com/api/payments/paymob/webhook");
        builder.UseSetting("Paymob:RedirectUrl", "https://example.com/payment");
        builder.UseSetting("Paymob:IntegrationIds:Card", FakePaymob.IntegrationId.ToString());
        builder.UseSetting("N8n:BaseUrl", "https://n8n.example.com");
        builder.UseSetting("N8n:WebhookSecret", FakeN8n.Secret);
        builder.UseSetting("Storage:RootPath", _uploads);
        builder.ConfigureTestServices(s =>
        {
            s.AddHttpClient<IAiAssistant, N8nAssistant>().ConfigurePrimaryHttpMessageHandler(() => N8n).SetHandlerLifetime(Timeout.InfiniteTimeSpan);
            s.AddHttpClient<IPaymentGateway, PaymobGateway>().ConfigurePrimaryHttpMessageHandler(() => Paymob).SetHandlerLifetime(Timeout.InfiniteTimeSpan);
            s.Replace(ServiceDescriptor.Singleton<TimeProvider>(Clock));
            s.Replace(ServiceDescriptor.Singleton<IEmailQueue>(Emails));
        });
    }

    public async Task InitializeAsync()
    {
        Assert.True(await FirstClinic.CreateAsync(Services, Email.Create(PlatformEmail).Value, default));
        Assert.False(await FirstClinic.CreateAsync(Services, Email.Create(PlatformEmail).Value, default));
        Platform = Client(FirstClinic.Slug);
        await Platform.AcceptInvitationAsync(PlatformEmail);
    }

    async Task IAsyncLifetime.DisposeAsync()
    {
        await using (var scope = Services.CreateAsyncScope()) await scope.ServiceProvider.GetRequiredService<NabdDbContext>().Database.EnsureDeletedAsync();
        if (Directory.Exists(_uploads)) Directory.Delete(_uploads, recursive: true);
        await DisposeAsync();
    }

    public ApiClient Client(string? clinic) => new(this, CreateClient(new() { BaseAddress = new("https://localhost"), HandleCookies = false }), clinic);

    /// <summary>A new clinic, made through the API, with its admin signed in.</summary>
    public async Task<(string Slug, Guid Id, ApiClient Admin)> NewClinicAsync(string timeZoneId = "Africa/Cairo")
    {
        var slug = $"clinic-{Guid.NewGuid():N}";
        var created = await Platform.PostAsync("/api/platform/clinics", new
        {
            slug, nameEn = "Clinic", nameAr = "عيادة", contactEmail = "info@example.com", contactPhone = "+201000000000", timeZoneId,
            adminEmail = "admin@example.com", adminNameEn = "Admin", adminNameAr = "مدير",
        });
        var admin = Client(slug);
        await admin.AcceptInvitationAsync("admin@example.com");
        return (slug, created.GetProperty("id").GetGuid(), admin);
    }

    /// <summary>Runs with direct database access inside one clinic.</summary>
    internal async Task<T> InClinicAsync<T>(Guid clinic, Func<NabdDbContext, Task<T>> work) =>
        await Services.GetRequiredService<TenantRunner>().RunAsync(clinic, s => work(s.GetRequiredService<NabdDbContext>()));

    internal string LastCode(string email) => CodePattern().Match(Emails.Sent.Last(m => m.To == email).Body).Value;

    [GeneratedRegex(@"\b\d{6}\b")]
    private static partial Regex CodePattern();
}

internal sealed class TestClock : TimeProvider
{
    public TimeSpan Offset { get; set; }
    public override DateTimeOffset GetUtcNow() => base.GetUtcNow() + Offset;
}

/// <summary>Every log line the API writes, with its exception, as text.</summary>
internal sealed class CapturedLogs : ILoggerProvider
{
    public ConcurrentQueue<string> Lines { get; } = new();
    public ILogger CreateLogger(string categoryName) => new Logger(this, categoryName);
    public void Dispose() { }

    private sealed class Logger(CapturedLogs logs, string category) : ILogger
    {
        public IDisposable? BeginScope<TState>(TState state) where TState : notnull => null;
        public bool IsEnabled(LogLevel logLevel) => true;
        public void Log<TState>(LogLevel logLevel, EventId eventId, TState state, Exception? exception, Func<TState, Exception?, string> formatter) =>
            logs.Lines.Enqueue($"{category}: {formatter(state, exception)} {exception}");
    }
}

internal sealed class CapturedEmails : IEmailQueue
{
    public ConcurrentQueue<EmailMessage> Sent { get; } = new();
    public void Enqueue(EmailMessage message) => Sent.Enqueue(message);
}

/// <summary>One browser: it keeps the access token and the refresh cookie.</summary>
public sealed class ApiClient(ApiFixture api, HttpClient http, string? clinic)
{
    public string? AccessToken { get; set; }
    public string? RefreshCookie { get; set; }
    public string? LastSetCookie { get; private set; }

    public ApiClient Copy() => new(api, http, clinic) { AccessToken = AccessToken, RefreshCookie = RefreshCookie };

    public async Task<HttpResponseMessage> SendAsync(HttpMethod method, string path, object? body = null)
    {
        using var request = new HttpRequestMessage(method, path) { Content = body is null ? null : JsonContent.Create(body) };
        if (clinic is not null) request.Headers.Add("X-NABD-Clinic", clinic);
        if (AccessToken is not null) request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", AccessToken);
        if (RefreshCookie is not null) request.Headers.Add("Cookie", RefreshCookie);
        var response = await http.SendAsync(request);
        if (response.Headers.TryGetValues("Set-Cookie", out var cookies))
        {
            LastSetCookie = cookies.Single();
            RefreshCookie = LastSetCookie.Split(';')[0];
        }

        return response;
    }

    public async Task<JsonElement> ExpectAsync(HttpStatusCode status, HttpMethod method, string path, object? body = null)
    {
        using var response = await SendAsync(method, path, body);
        var text = await response.Content.ReadAsStringAsync();
        Assert.True(status == response.StatusCode, $"{method} {path}: expected {status}, got {response.StatusCode}. {text}");
        return text.Length == 0 ? default : JsonDocument.Parse(text).RootElement;
    }

    public Task<JsonElement> GetAsync(string path) => ExpectAsync(HttpStatusCode.OK, HttpMethod.Get, path);
    public Task<JsonElement> PostAsync(string path, object? body = null) => ExpectAsync(HttpStatusCode.OK, HttpMethod.Post, path, body);
    public Task<JsonElement> PutAsync(string path, object body) => ExpectAsync(HttpStatusCode.OK, HttpMethod.Put, path, body);

    public async Task FailsAsync(HttpStatusCode status, string code, HttpMethod method, string path, object? body = null) =>
        Assert.Equal(code, (await ExpectAsync(status, method, path, body)).GetProperty("code").GetString());

    public async Task<JsonElement> SignInWithAsync(string path, object body)
    {
        var session = await PostAsync(path, body);
        AccessToken = session.GetProperty("accessToken").GetString();
        return session.GetProperty("user");
    }

    public Task<JsonElement> LoginAsync(string email, string password = ApiFixture.Password) => SignInWithAsync("/api/auth/login", new { email, password });

    public async Task<Guid> RegisterAsync(string email, string password = ApiFixture.Password) =>
        (await PostAsync("/api/auth/register", new { nameEn = "Test Patient", nameAr = "مريض", email, password, dateOfBirth = "1990-05-01", gender = "female" }))
        .GetProperty("challengeId").GetGuid();

    public async Task<JsonElement> NewPatientAsync(string email)
    {
        var challengeId = await RegisterAsync(email);
        return await SignInWithAsync("/api/auth/verify-otp", new { challengeId, code = api.LastCode(email) });
    }

    public async Task SetPasswordAsync(string email, string newPassword)
    {
        var challengeId = (await PostAsync("/api/auth/forgot-password", new { email })).GetProperty("challengeId").GetGuid();
        await ExpectAsync(HttpStatusCode.NoContent, HttpMethod.Post, "/api/auth/reset-password", new { challengeId, code = api.LastCode(email), newPassword });
    }

    public async Task<JsonElement> AcceptInvitationAsync(string email)
    {
        await SetPasswordAsync(email, ApiFixture.Password);
        return await LoginAsync(email);
    }
}
