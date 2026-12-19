using System.Net;

namespace Nabd.WebApi.Tests;

public class AuthTests(ApiFixture api) : IClassFixture<ApiFixture>
{
    private const string Clinic = "nabd";
    private static string NewEmail() => $"p{Guid.NewGuid():N}@example.com";

    [Fact]
    public async Task Patient_registers_confirms_and_is_signed_in()
    {
        var (browser, email) = (api.Client(Clinic), NewEmail());
        var id = await browser.RegisterAsync(email);
        await browser.FailsAsync(HttpStatusCode.Forbidden, "user.email_unconfirmed", HttpMethod.Post, "/api/auth/login", new { email, password = ApiFixture.Password });

        var code = api.LastCode(email);
        var wrong = code == "000000" ? "000001" : "000000";
        await browser.FailsAsync(HttpStatusCode.BadRequest, "otp.invalid", HttpMethod.Post, "/api/auth/verify-otp", new { challengeId = id, code = wrong });
        var user = await browser.SignInWithAsync("/api/auth/verify-otp", new { challengeId = id, code });
        Assert.Equal("patient", user.GetProperty("role").GetString());
        Assert.NotEqual(Guid.Empty, user.GetProperty("patientId").GetGuid());
        foreach (var flag in new[] { "httponly", "secure", "samesite=strict", "path=/api/auth" }) Assert.Contains(flag, browser.LastSetCookie!.ToLowerInvariant());

        Assert.Equal(email, (await browser.GetAsync("/api/me")).GetProperty("email").GetString());
        await browser.FailsAsync(HttpStatusCode.BadRequest, "otp.invalid", HttpMethod.Post, "/api/auth/verify-otp", new { challengeId = id, code });
        await api.Client(Clinic).LoginAsync(email.ToUpperInvariant());
    }

    [Fact]
    public async Task Signing_up_with_a_used_email_tells_only_its_owner()
    {
        var email = NewEmail();
        await api.Client(Clinic).NewPatientAsync(email);
        var stranger = api.Client(Clinic);
        var id = await stranger.RegisterAsync(email, "Another-pass-9");
        var mail = api.Emails.Sent.Last(m => m.To == email);
        Assert.Contains("already have", mail.Subject);
        Assert.DoesNotMatch(@"\d{6}", mail.Body);
        api.Clock.Offset = TimeSpan.FromSeconds(61);
        await stranger.ExpectAsync(HttpStatusCode.NoContent, HttpMethod.Post, "/api/auth/resend-otp", new { challengeId = id });
        api.Clock.Offset = default;
        Assert.Same(mail, api.Emails.Sent.Last(m => m.To == email));
        await api.Client(Clinic).LoginAsync(email);

        var unknown = await stranger.PostAsync("/api/auth/forgot-password", new { email = NewEmail() });
        Assert.NotEqual(Guid.Empty, unknown.GetProperty("challengeId").GetGuid());
    }

    [Fact]
    public async Task Attacker_who_signs_up_first_with_a_victims_email_gets_nothing()
    {
        var email = NewEmail();
        var (attacker, victim) = (api.Client(Clinic), api.Client(Clinic));
        var attackerId = await attacker.RegisterAsync(email, "Attacker-pass-1");
        var victimId = await victim.RegisterAsync(email);
        var code = api.LastCode(email);
        await attacker.FailsAsync(HttpStatusCode.BadRequest, "otp.invalid", HttpMethod.Post, "/api/auth/verify-otp", new { challengeId = attackerId, code });
        await victim.SignInWithAsync("/api/auth/verify-otp", new { challengeId = victimId, code });
        await attacker.FailsAsync(HttpStatusCode.Unauthorized, "auth.invalid", HttpMethod.Post, "/api/auth/login", new { email, password = "Attacker-pass-1" });
    }

    [Fact]
    public async Task Parallel_code_guesses_cannot_pass_the_limit()
    {
        var email = NewEmail();
        var browser = api.Client(Clinic);
        var id = await browser.RegisterAsync(email);
        var code = api.LastCode(email);
        var guesses = Enumerable.Range(0, 1000).Select(i => i.ToString("D6")).Where(g => g != code).Take(24);
        var statuses = await Task.WhenAll(guesses.Select(async g =>
        {
            using var r = await api.Client(Clinic).SendAsync(HttpMethod.Post, "/api/auth/verify-otp", new { challengeId = id, code = g });
            return r.StatusCode;
        }));
        Assert.All(statuses, s => Assert.True(s is HttpStatusCode.BadRequest or HttpStatusCode.Conflict, s.ToString()));
        await browser.FailsAsync(HttpStatusCode.BadRequest, "otp.invalid", HttpMethod.Post, "/api/auth/verify-otp", new { challengeId = id, code });
    }

    [Fact]
    public async Task Resent_code_replaces_the_old_one_and_is_limited()
    {
        var email = NewEmail();
        var browser = api.Client(Clinic);
        var id = await browser.RegisterAsync(email);
        int Count() => api.Emails.Sent.Count(m => m.To == email);
        Task Resend() => browser.ExpectAsync(HttpStatusCode.NoContent, HttpMethod.Post, "/api/auth/resend-otp", new { challengeId = id });

        await Resend();
        Assert.Equal(1, Count());
        for (var i = 1; i <= 8; i++)
        {
            api.Clock.Offset = TimeSpan.FromSeconds(61 * i);
            await Resend();
        }

        api.Clock.Offset = default;
        Assert.Equal(5, Count());
    }

    [Fact]
    public async Task Locked_account_refuses_the_right_password_until_it_is_reset()
    {
        var email = NewEmail();
        var owner = api.Client(Clinic);
        await owner.NewPatientAsync(email);
        await Task.WhenAll(Enumerable.Range(0, 20).Select(async i =>
        {
            using var r = await api.Client(Clinic).SendAsync(HttpMethod.Post, "/api/auth/login", new { email, password = $"Wrong-{i}" });
        }));
        var browser = api.Client(Clinic);
        await browser.FailsAsync(HttpStatusCode.Unauthorized, "auth.invalid", HttpMethod.Post, "/api/auth/login", new { email, password = ApiFixture.Password });

        // A reset unlocks the account and ends every earlier session.
        await browser.SetPasswordAsync(email, "Brand-new-pass-2");
        await browser.LoginAsync(email, "Brand-new-pass-2");
        await owner.ExpectAsync(HttpStatusCode.Unauthorized, HttpMethod.Get, "/api/me");
        await owner.FailsAsync(HttpStatusCode.Unauthorized, "token.invalid", HttpMethod.Post, "/api/auth/refresh");
    }

    [Fact]
    public async Task Refresh_rotates_and_a_stolen_old_token_ends_the_session()
    {
        var browser = api.Client(Clinic);
        await browser.NewPatientAsync(NewEmail());
        var (thief, otherTab) = (browser.Copy(), browser.Copy());
        await browser.SignInWithAsync("/api/auth/refresh", new { });
        await browser.GetAsync("/api/me");
        await otherTab.FailsAsync(HttpStatusCode.Conflict, "token.already_rotated", HttpMethod.Post, "/api/auth/refresh");

        api.Clock.Offset = TimeSpan.FromSeconds(11);
        await thief.FailsAsync(HttpStatusCode.Unauthorized, "token.invalid", HttpMethod.Post, "/api/auth/refresh");
        await browser.FailsAsync(HttpStatusCode.Unauthorized, "token.invalid", HttpMethod.Post, "/api/auth/refresh");
        api.Clock.Offset = default;
    }

    [Fact]
    public async Task Logout_ends_this_session_only()
    {
        var email = NewEmail();
        var (phone, laptop) = (api.Client(Clinic), api.Client(Clinic));
        await phone.NewPatientAsync(email);
        await laptop.LoginAsync(email);
        var copy = phone.Copy();
        await phone.ExpectAsync(HttpStatusCode.NoContent, HttpMethod.Post, "/api/auth/logout");
        await copy.FailsAsync(HttpStatusCode.Unauthorized, "token.invalid", HttpMethod.Post, "/api/auth/refresh");
        await laptop.SignInWithAsync("/api/auth/refresh", new { });
    }

    [Fact]
    public async Task Code_sign_in_works_and_codes_fit_one_purpose()
    {
        var email = NewEmail();
        var browser = api.Client(Clinic);
        await browser.NewPatientAsync(email);
        var id = (await browser.PostAsync("/api/auth/login-code", new { email })).GetProperty("challengeId").GetGuid();
        var code = api.LastCode(email);
        await browser.FailsAsync(HttpStatusCode.BadRequest, "otp.invalid", HttpMethod.Post, "/api/auth/reset-password", new { challengeId = id, code, newPassword = "Brand-new-pass-2" });
        await browser.SignInWithAsync("/api/auth/login-code/verify", new { challengeId = id, code });
    }

    [Fact]
    public async Task Bad_input_gets_clear_field_errors()
    {
        var browser = api.Client(Clinic);
        var body = new { email = "not-an-email", password = "short", dateOfBirth = "2990-01-01", gender = "male" };
        var problem = await browser.ExpectAsync(HttpStatusCode.BadRequest, HttpMethod.Post, "/api/auth/register", body);
        Assert.Equal("validation", problem.GetProperty("code").GetString());
        Assert.Equal(["dateOfBirth", "email", "nameAr", "password"], problem.GetProperty("errors").EnumerateObject().Select(p => p.Name).Order());
        var unreadable = await browser.ExpectAsync(HttpStatusCode.BadRequest, HttpMethod.Post, "/api/auth/register", new { gender = "unknown" });
        Assert.Equal(("request.invalid", false), (unreadable.GetProperty("code").GetString(), unreadable.TryGetProperty("errors", out _)));
        await browser.FailsAsync(HttpStatusCode.BadRequest, "request.invalid", HttpMethod.Post, "/api/auth/register", new { gender = 1 });
        await browser.FailsAsync(HttpStatusCode.Unauthorized, "auth.invalid", HttpMethod.Post, "/api/auth/login", new { });
    }
}
