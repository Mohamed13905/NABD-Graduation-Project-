using System.Net;
using System.Text.Json;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Nabd.Application;
using Nabd.Application.Access;
using Nabd.Domain.Appointments;
using Nabd.Domain.Catalogue;
using Nabd.Domain.Conversations;
using Nabd.Domain.Identity;
using Nabd.Domain.Records;
using Nabd.Domain.Tests;
using Nabd.Infrastructure.Persistence;

namespace Nabd.WebApi.Tests;

public class ClinicTests(ApiFixture api) : IClassFixture<ApiFixture>
{
    private static object Specialty(string? collection, string module = "none") => new
    {
        nameEn = "Cardiology", nameAr = "القلب", descriptionEn = "Heart", descriptionAr = "القلب", icon = "Heart", module,
        isActive = true, isBookable = true, aiEnabled = collection is not null, qdrantCollectionName = collection,
    };

    private static object Doctor(bool isActive = true, params string[] keys) => new
    {
        nameEn = "Dr Test", nameAr = "د. اختبار", titleEn = "Consultant", titleAr = "استشاري", bioEn = "Bio", bioAr = "نبذة", years = 5, fee = 300, specialtyKeys = keys, isActive,
    };

    private async Task<(ApiClient Client, Guid Id)> NewDoctorAsync(string slug, ApiClient admin, string email, params string[] keys)
    {
        var created = await admin.PostAsync("/api/admin/doctors", new { email, details = Doctor(true, keys) });
        var client = api.Client(slug);
        await client.AcceptInvitationAsync(email);
        return (client, created.GetProperty("id").GetGuid());
    }

    [Fact]
    public void Only_the_listed_endpoints_are_open_to_visitors()
    {
        _ = api.Server;
        var open = api.Services.GetRequiredService<EndpointDataSource>().Endpoints.OfType<RouteEndpoint>()
            .Where(e => e.Metadata.GetMetadata<IAllowAnonymous>() is not null).Select(e => e.RoutePattern.RawText!.TrimEnd('/')).Where(p => !p.StartsWith("/api/auth/")).Order();
        Assert.Equal(["/api/articles", "/api/articles/{id:guid}/cover/{key}", "/api/branches", "/api/clinic", "/api/doctors", "/api/doctors/{id:guid}/dates", "/api/doctors/{id:guid}/slots", "/api/payments/paymob/webhook", "/api/specialties", "/api/webhooks/n8n/case-summary", "/health", "/health/live"], open);
    }

    [Fact]
    public async Task Every_protected_endpoint_checks_the_role()
    {
        var (slug, _, admin) = await api.NewClinicAsync();
        var (visitor, patient) = (api.Client(slug), api.Client(slug));
        await patient.NewPatientAsync("patient@example.com");
        await admin.PostAsync("/api/admin/specialties", new { key = "cardiology", details = Specialty(null) });
        var (doctor, _) = await NewDoctorAsync(slug, admin, "doctor@example.com", "cardiology");

        var routes = api.Services.GetRequiredService<EndpointDataSource>().Endpoints.OfType<RouteEndpoint>()
            .Where(e => e.Metadata.GetMetadata<IAllowAnonymous>() is null && e.RoutePattern.RawText!.StartsWith("/api"))
            .Select(e => (Path: e.RoutePattern.RawText!.Replace("{key}", "x").Replace("{id:guid}", Guid.Empty.ToString()).Replace("{scheduleId:guid}", Guid.Empty.ToString()).Replace("{conversationId:guid}", Guid.Empty.ToString()),
                Method: new HttpMethod(e.Metadata.GetMetadata<HttpMethodMetadata>()!.HttpMethods[0]))).ToList();
        Assert.True(routes.Count >= 40);
        foreach (var (path, method) in routes)
        {
            var denied = path switch
            {
                _ when path.StartsWith("/api/platform") => new[] { patient, doctor, admin },
                _ when path.StartsWith("/api/admin") => [patient, doctor],
                _ when path.StartsWith("/api/patients") => [patient, admin],
                _ when path.StartsWith("/api/conversations") => [doctor, admin],
                _ when path.StartsWith("/api/emergencies") => [patient],
                _ when path.StartsWith("/api/reviews") => [patient, admin],
                "/api/profile" => [doctor, admin],
                "/api/prescriptions" or "/api/documents" => [admin],
                _ when path.StartsWith("/api/documents/") => [patient, admin],
                "/api/physio/sessions" when method == HttpMethod.Post => [doctor, admin],
                "/api/physio/prescriptions" when method == HttpMethod.Post => [patient, admin],
                _ when path.StartsWith("/api/physio/sessions/") => [patient, admin],
                _ when path.StartsWith("/api/physio") => [admin],
                _ when path.StartsWith("/api/messages") || path.StartsWith("/api/chat/messages/") => [admin],
                _ when path.StartsWith("/api/articles") => [patient, admin],
                "/api/appointments/hold" or "/api/appointments/mine" or "/api/queue/mine" or "/api/payments/methods" or "/api/payments/checkout" => [doctor, admin],
                _ when path.StartsWith("/api/queue") && path != "/api/queue/check-in" => [patient],
                _ when path.TrimEnd('/') == "/api/appointments" || path.EndsWith("/complete") || path.EndsWith("/no-show") => [patient],
                // Open to every role. The handlers then look for the record among those the user may see.
                _ when path == "/api/me" || path.StartsWith("/api/files/") || path == "/api/queue/check-in" || path.StartsWith("/api/appointments/") || path.StartsWith("/api/payments/") || path.StartsWith("/api/notifications") => [],
                _ => throw new InvalidOperationException($"Say who may call {path}."),
            };
            await visitor.ExpectAsync(HttpStatusCode.Unauthorized, method, path);
            foreach (var client in denied) await client.ExpectAsync(HttpStatusCode.Forbidden, method, path);
        }
    }

    [Fact]
    public async Task Clinics_are_separate_over_http()
    {
        var (slugA, _, adminA) = await api.NewClinicAsync();
        var (slugB, idB, adminB) = await api.NewClinicAsync();
        var collection = $"c{Guid.NewGuid():N}";
        await adminA.PostAsync("/api/admin/specialties", new { key = "cardiology", details = Specialty(collection) });
        var (_, doctorId) = await NewDoctorAsync(slugA, adminA, "doctor@example.com", "cardiology");

        Assert.Equal(1, (await api.Client(slugA).GetAsync("/api/doctors?specialtyKey=cardiology")).GetArrayLength());
        Assert.Equal(0, (await api.Client(slugB).GetAsync("/api/doctors")).GetArrayLength());
        await adminB.PostAsync("/api/admin/specialties", new { key = "cardiology", details = Specialty(null) });
        await adminB.FailsAsync(HttpStatusCode.NotFound, "doctor.not_found", HttpMethod.Put, $"/api/admin/doctors/{doctorId}", Doctor(false, "cardiology"));
        await adminB.FailsAsync(HttpStatusCode.Conflict, "specialty.collection_taken", HttpMethod.Put, "/api/admin/specialties/cardiology", Specialty(collection));

        // The token decides the clinic. A header naming another clinic changes nothing.
        var tricked = api.Client(slugA);
        tricked.AccessToken = adminB.AccessToken;
        Assert.Equal(slugB, (await tricked.GetAsync("/api/clinic")).GetProperty("slug").GetString());
        await api.Client(slugB).FailsAsync(HttpStatusCode.Unauthorized, "auth.invalid", HttpMethod.Post, "/api/auth/login", new { email = "doctor@example.com", password = ApiFixture.Password });

        // Turning a clinic off takes effect at once.
        await api.Platform.ExpectAsync(HttpStatusCode.NoContent, HttpMethod.Put, $"/api/platform/clinics/{idB}/active", new { isActive = false });
        await api.Client(slugB).FailsAsync(HttpStatusCode.NotFound, "clinic.not_found", HttpMethod.Get, "/api/clinic");
        await adminB.ExpectAsync(HttpStatusCode.NotFound, HttpMethod.Get, "/api/admin/users");
    }

    [Fact]
    public async Task Invited_doctor_cannot_be_taken_over_and_loses_access_at_once()
    {
        var (slug, _, admin) = await api.NewClinicAsync();
        await admin.PostAsync("/api/admin/specialties", new { key = "physio", details = Specialty(null, "physical_therapy") });
        const string email = "therapist@example.com";
        var id = (await admin.PostAsync("/api/admin/doctors", new { email, details = Doctor(true, "physio") })).GetProperty("id").GetGuid();

        // Signing up as a patient with the invited address must not touch the staff account.
        var stranger = api.Client(slug);
        await stranger.RegisterAsync(email, "Stranger-pass-1");
        await stranger.FailsAsync(HttpStatusCode.Unauthorized, "auth.invalid", HttpMethod.Post, "/api/auth/login", new { email, password = "Stranger-pass-1" });

        var doctor = api.Client(slug);
        var user = await doctor.AcceptInvitationAsync(email);
        Assert.Equal(("doctor", "physio", true), (user.GetProperty("role").GetString(), user.GetProperty("specialtyKeys")[0].GetString(), user.GetProperty("canUsePhysicalTherapy").GetBoolean()));

        await admin.PutAsync($"/api/admin/doctors/{id}", Doctor(false, "physio"));
        await doctor.ExpectAsync(HttpStatusCode.Unauthorized, HttpMethod.Get, "/api/me");
        await doctor.ExpectAsync(HttpStatusCode.Unauthorized, HttpMethod.Post, "/api/auth/refresh");
        Assert.Equal(0, (await stranger.GetAsync("/api/doctors")).GetArrayLength());
        Assert.Equal(1, (await admin.GetAsync("/api/admin/doctors")).GetArrayLength());
    }

    [Fact]
    public async Task Admin_manages_branding_specialties_branches_and_schedules()
    {
        var (slug, _, admin) = await api.NewClinicAsync();
        object Settings(string color) => new { nameEn = "Blue Clinic", nameAr = "العيادة الزرقاء", contactEmail = "hi@example.com", contactPhone = "+201111111111", primaryColor = color, secondaryColor = "#ffffff", theme = "dark", language = "en" };
        await admin.PutAsync("/api/admin/clinic", Settings("#112233"));
        await admin.FailsAsync(HttpStatusCode.BadRequest, "branding.color", HttpMethod.Put, "/api/admin/clinic", Settings("blue"));
        var clinic = await api.Client(slug).GetAsync("/api/clinic");
        Assert.Equal(("#112233", "dark"), (clinic.GetProperty("primaryColor").GetString(), clinic.GetProperty("theme").GetString()));

        await admin.PostAsync("/api/admin/specialties", new { key = "cardiology", details = Specialty($"c{Guid.NewGuid():N}") });
        await admin.FailsAsync(HttpStatusCode.Conflict, "specialty.key_taken", HttpMethod.Post, "/api/admin/specialties", new { key = "cardiology", details = Specialty(null) });
        await admin.FailsAsync(HttpStatusCode.NotFound, "specialty.not_found", HttpMethod.Put, "/api/admin/specialties/nope", Specialty(null));
        Assert.DoesNotContain("qdrant", (await api.Client(slug).GetAsync("/api/specialties")).GetRawText(), StringComparison.OrdinalIgnoreCase);

        var branch = await admin.PostAsync("/api/admin/branches", new { nameEn = "Main", nameAr = "الرئيسي", addressEn = "St", addressAr = "شارع", phone = "+201111111111", isActive = true });
        var (_, doctorId) = await NewDoctorAsync(slug, admin, "doctor@example.com", "cardiology");
        var shift = new { branchId = branch.GetProperty("id").GetGuid(), day = "sunday", startTime = "09:00", endTime = "12:00", slotMinutes = 30 };
        var schedule = await admin.PostAsync($"/api/admin/doctors/{doctorId}/schedules", shift);
        Assert.Equal("09:00", schedule.GetProperty("startTime").GetString());
        await admin.FailsAsync(HttpStatusCode.Conflict, "schedule.overlap", HttpMethod.Post, $"/api/admin/doctors/{doctorId}/schedules", shift);
        await admin.ExpectAsync(HttpStatusCode.NoContent, HttpMethod.Delete, $"/api/admin/doctors/{doctorId}/schedules/{schedule.GetProperty("id").GetGuid()}");

        await admin.PutAsync("/api/admin/power-bi", new { url = "https://app.powerbi.com/view?r=1" });
        await admin.FailsAsync(HttpStatusCode.BadRequest, "tenant.power_bi", HttpMethod.Put, "/api/admin/power-bi", new { url = "https://evil.example/" });
        await admin.FailsAsync(HttpStatusCode.Conflict, "user.email_taken", HttpMethod.Post, "/api/admin/admins", new { email = "doctor@example.com", nameEn = "X" });
        var me = (await admin.GetAsync("/api/me")).GetProperty("id").GetGuid();
        await admin.FailsAsync(HttpStatusCode.Conflict, "user.self", HttpMethod.Put, $"/api/admin/users/{me}/active", new { isActive = false });
        Assert.Equal(1, (await admin.GetAsync("/api/admin/users?role=doctor")).GetProperty("total").GetInt32());
        await admin.FailsAsync(HttpStatusCode.BadRequest, "user.role", HttpMethod.Get, "/api/admin/users?role=1");
    }

    [Fact]
    public async Task Patient_edits_only_their_own_profile()
    {
        var patient = api.Client("nabd");
        await patient.NewPatientAsync($"p{Guid.NewGuid():N}@example.com");
        object Profile(string blood, params string[] allergies) => new { nameEn = "New Name", dateOfBirth = "1991-01-01", phone = "+201000000001", area = "Maadi", bloodType = blood, allergies, chronic = new[] { "Asthma" } };
        await patient.PutAsync("/api/profile", Profile("O+", "Dust", "Latex", "dust"));
        var saved = await patient.PutAsync("/api/profile", Profile("O+", "Latex", "Penicillin"));
        Assert.Equal(["Latex", "Penicillin"], saved.GetProperty("allergies").EnumerateArray().Select(x => x.GetString()));
        await patient.FailsAsync(HttpStatusCode.BadRequest, "patient.blood_type", HttpMethod.Put, "/api/profile", Profile("Z"));
        Assert.Equal("New Name", (await patient.GetAsync("/api/me")).GetProperty("nameEn").GetString());
    }

    [Fact]
    public async Task Each_role_sees_only_its_own_records()
    {
        var (slug, clinicId, admin) = await api.NewClinicAsync();
        await admin.PostAsync("/api/admin/specialties", new { key = "cardiology", details = Specialty($"c{Guid.NewGuid():N}") });
        await admin.PostAsync("/api/admin/specialties", new { key = "physio", details = Specialty($"c{Guid.NewGuid():N}", "physical_therapy") });
        await admin.PostAsync("/api/admin/branches", new { nameEn = "Main", addressEn = "St", phone = "+201111111111", isActive = true });
        var (heart, heartId) = await NewDoctorAsync(slug, admin, "heart@example.com", "cardiology");
        var (physio, physioId) = await NewDoctorAsync(slug, admin, "physio@example.com", "physio");
        var colleague = (await NewDoctorAsync(slug, admin, "colleague@example.com", "cardiology")).Client;
        JsonElement[] people = [await api.Client(slug).NewPatientAsync("one@example.com"), await api.Client(slug).NewPatientAsync("two@example.com")];
        var (one, two) = (people[0].GetProperty("patientId").GetGuid(), people[1].GetProperty("patientId").GetGuid());

        // Patient one talks to cardiology, assigned to one doctor. Patient two has a physical therapy visit and an emergency.
        await api.InClinicAsync(clinicId, async db =>
        {
            var specialties = await db.Specialties.ToDictionaryAsync(s => s.Key);
            var doctors = await db.Doctors.Include(d => d.Specialties).ToDictionaryAsync(d => d.Id);
            var branch = await db.Branches.SingleAsync();
            var now = Samples.Now;

            var review = Samples.Pending(specialties["cardiology"], one);
            review.AssignReviewer(doctors[heartId]);
            var open = Samples.Chat(specialties["cardiology"], two);
            var emergency = Samples.Chat(specialties["physio"], two);
            emergency.RaiseEmergency("Call 123", ["chest pain"], now);
            var visit = Samples.Hold(doctors[physioId], specialties["physio"].Id, two, branch.Id);
            visit.Confirm(now);
            var held = Samples.Hold(doctors[heartId], specialties["cardiology"].Id, two, branch.Id, hour: 3);
            var userId = await db.Patients.Where(p => p.Id == one).Select(p => p.UserId).SingleAsync();
            var upload = MedicalFile.Create(one, userId, specialties["cardiology"].Id, MedicalFileKind.Lab, "a.pdf", "application/pdf", 10, null).Value;
            var photo = MedicalFile.Create(two, userId, specialties["cardiology"].Id, MedicalFileKind.ChatAttachment, "b.png", "image/png", 10, null).Value;
            open.AddPatientMessage(null, photo.Id, Guid.NewGuid(), now);
            db.AddRange(review, open, emergency, visit, held, upload, photo);
            db.Add(MedicalRecord.Create(one, doctors[heartId], specialties["cardiology"].Id, null, new(2027, 1, 1), "Fine", null).Value);
            db.Add(MedicalRecord.Create(one, doctors[physioId], specialties["physio"].Id, null, new(2027, 1, 1), "Knee", null).Value);
            return await db.SaveChangesAsync();
        });

        async Task<Guid[]> PatientsOf(ApiClient c) => [.. (await c.GetAsync("/api/patients")).GetProperty("items").EnumerateArray().Select(p => p.GetProperty("id").GetGuid())];
        Assert.Equal([one], await PatientsOf(heart));
        Assert.Equal([two], await PatientsOf(physio));
        // Patient one sent a lab file to cardiology, so every cardiologist may open their record.
        Assert.Equal([one], await PatientsOf(colleague));
        await heart.GetAsync($"/api/patients/{one}");
        await heart.FailsAsync(HttpStatusCode.NotFound, "patient.not_found", HttpMethod.Get, $"/api/patients/{two}");

        // Conversations, appointments, records, files, physical therapy.
        Assert.Equal((1, 1, 1, 1, false), await SeenBy(clinicId, "heart@example.com"));
        Assert.Equal((0, 0, 1, 1, false), await SeenBy(clinicId, "colleague@example.com"));
        Assert.Equal((1, 1, 0, 0, true), await SeenBy(clinicId, "physio@example.com"));
        Assert.Equal((1, 0, 2, 1, false), await SeenBy(clinicId, "one@example.com"));
        Assert.Equal((2, 2, 0, 1, true), await SeenBy(clinicId, "two@example.com"));
        Assert.Equal((1, 2, 0, 0, false), await SeenBy(clinicId, "admin@example.com"));
    }

    private Task<(int, int, int, int, bool)> SeenBy(Guid clinic, string email) => api.InClinicAsync(clinic, async db =>
    {
        var address = Domain.Common.Email.Create(email).Value;
        var user = await db.Users.SingleAsync(u => u.Email == address);
        var rules = new AccessRules(db, new SignedInAs(user.Id, user.Role));
        return (await (await rules.ConversationsAsync(default)).CountAsync(), await (await rules.AppointmentsAsync(default)).CountAsync(),
            await (await rules.MedicalRecordsAsync(default)).CountAsync(), await (await rules.MedicalFilesAsync(default)).CountAsync(),
            await rules.CanUsePhysicalTherapyAsync(default));
    });

    private sealed record SignedInAs(Guid UserId, UserRole Role) : ICurrentUser
    {
        public bool IsSignedIn => true;
    }

    [Fact]
    public async Task Cleanup_removes_only_expired_sign_in_data()
    {
        var patient = api.Client("nabd");
        await patient.NewPatientAsync($"p{Guid.NewGuid():N}@example.com");
        await using var scope = api.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<NabdDbContext>();
        await ExpiredSignInCleanup.RunAsync(db, DateTime.UtcNow.AddDays(2), default);
        Assert.False(await db.OtpCodes.IgnoreQueryFilters().AnyAsync());
        await patient.SignInWithAsync("/api/auth/refresh", new { });
    }

    [Fact]
    public async Task Api_description_and_cors_work()
    {
        using var http = api.CreateClient();
        var swagger = JsonDocument.Parse(await http.GetStringAsync("/swagger/v1/swagger.json")).RootElement;
        Assert.True(swagger.GetProperty("paths").TryGetProperty("/api/auth/login", out _));
        Assert.Contains("platform_admin", swagger.GetRawText());

        async Task<bool> Allowed(string origin)
        {
            using var request = new HttpRequestMessage(HttpMethod.Get, "/api/clinic");
            request.Headers.Add("Origin", origin);
            return (await http.SendAsync(request)).Headers.Contains("Access-Control-Allow-Origin");
        }

        Assert.True(await Allowed("http://localhost:5173"));
        Assert.False(await Allowed("https://evil.example"));
    }

    [Fact]
    public async Task Sign_in_requests_are_rate_limited()
    {
        await using var limited = api.WithWebHostBuilder(b => b.UseSetting("RateLimit:AuthPerMinute", "3"));
        using var http = limited.CreateClient();
        for (var i = 0; i < 3; i++) Assert.Equal(HttpStatusCode.NoContent, (await http.PostAsync("/api/auth/logout", null)).StatusCode);
        using var blocked = await http.PostAsync("/api/auth/logout", null);
        Assert.Equal(HttpStatusCode.TooManyRequests, blocked.StatusCode);
        Assert.Contains("rate_limit", await blocked.Content.ReadAsStringAsync());
    }

    [Theory]
    [InlineData("Development", "Jwt:SigningKey", "short", "Jwt:SigningKey")]
    [InlineData("Development", "Paymob:HmacSecret", "", "Paymob is only partly set up")]
    [InlineData("Production", "GmailOtp:Username", "", "GmailOtp:Username")]
    public async Task Unsafe_settings_stop_the_start(string environment, string key, string value, string expected)
    {
        await using var app = api.WithWebHostBuilder(b => b.UseEnvironment(environment).UseSetting(key, value));
        var error = Assert.ThrowsAny<Exception>(() => app.CreateClient());
        Assert.Contains(expected, error.ToString());
    }
}
