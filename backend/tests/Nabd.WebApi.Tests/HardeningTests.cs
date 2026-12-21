using System.Net;
using System.Text.Json;
using Microsoft.AspNetCore.Hosting;

namespace Nabd.WebApi.Tests;

public class HardeningTests(ApiFixture fixture) : ChatSteps(fixture), IClassFixture<ApiFixture>
{
    [Fact]
    public async Task Responses_cannot_run_as_a_page_and_health_checks_answer()
    {
        using var http = api.CreateClient();
        using var clinic = await http.GetAsync("/api/clinic");
        Assert.Equal(HttpStatusCode.OK, clinic.StatusCode);
        Assert.Equal("nosniff", clinic.Headers.GetValues("X-Content-Type-Options").Single());
        Assert.Equal("DENY", clinic.Headers.GetValues("X-Frame-Options").Single());
        Assert.Equal("no-referrer", clinic.Headers.GetValues("Referrer-Policy").Single());
        Assert.Equal("default-src 'none'; frame-ancestors 'none'", clinic.Headers.GetValues("Content-Security-Policy").Single());

        // An error is a response too.
        using var missing = await http.GetAsync("/api/doctors/00000000-0000-0000-0000-000000000001");
        Assert.Equal("nosniff", missing.Headers.GetValues("X-Content-Type-Options").Single());

        foreach (var path in new[] { "/health/live", "/health" })
        {
            using var health = await http.GetAsync(path);
            Assert.Equal((HttpStatusCode.OK, "Healthy"), (health.StatusCode, await health.Content.ReadAsStringAsync()));
        }
    }

    [Fact]
    public async Task Too_many_requests_are_refused_but_health_checks_never_are()
    {
        await using var strict = api.WithWebHostBuilder(b => b.UseSetting("RateLimit:PerMinute", "3"));
        using var http = strict.CreateClient();
        var answers = new List<HttpStatusCode>();
        for (var i = 0; i < 4; i++)
        {
            using var r = await http.GetAsync("/api/specialties");
            answers.Add(r.StatusCode);
            if (r.StatusCode == HttpStatusCode.TooManyRequests)
            {
                Assert.Equal("60", r.Headers.GetValues("Retry-After").Single());
                Assert.Equal("rate_limit", JsonDocument.Parse(await r.Content.ReadAsStringAsync()).RootElement.GetProperty("code").GetString());
            }
        }

        Assert.Equal([HttpStatusCode.OK, HttpStatusCode.OK, HttpStatusCode.OK, HttpStatusCode.TooManyRequests], answers);
        for (var i = 0; i < 5; i++)
        {
            using var health = await http.GetAsync("/health/live");
            Assert.Equal(HttpStatusCode.OK, health.StatusCode);
        }
    }

    [Fact]
    public async Task Logs_never_hold_what_patients_and_doctors_write()
    {
        var marker = $"zq{Guid.NewGuid():N}";
        var c = await NewClinicAsync();
        var patient = await NewPatientAsync(c, "one@example.com");
        var patientId = (await patient.GetAsync("/api/me")).GetProperty("patientId").GetGuid();

        // The AI chat, ending in an emergency, which alerts the doctors.
        var chat = await StartAsync(patient);
        await SayAsync(patient, chat, $"I feel tired {marker}");
        await SayAsync(patient, chat, $"I have severe chest pain {marker}");

        // A visit, a message each way, and a prescription.
        await BookAsync(c, patient, (await FreeAsync(c))[0]);
        await patient.PostAsync("/api/messages", new { doctorId = c.DoctorId, text = $"Is the dose right? {marker}" });
        await c.Doctor.PostAsync("/api/messages", new { patientId, text = $"Yes, keep it. {marker}" });
        await c.Doctor.PostAsync("/api/prescriptions", new
        {
            patientId, diagnosis = $"Hypertension {marker}", notes = $"Low salt {marker}",
            medications = new[] { new { name = $"Amlodipine {marker}", dosage = "5 mg", frequency = "Once a day", duration = "30 days", instructions = marker } },
            tests = new[] { new { name = $"Lipid panel {marker}", kind = "lab" } },
        });

        // Refused input is not logged either.
        await c.Doctor.ExpectAsync(HttpStatusCode.BadRequest, Post, "/api/prescriptions",
            new { patientId, diagnosis = marker + new string('x', 5000), medications = Array.Empty<object>(), tests = Array.Empty<object>() });

        Assert.NotEmpty(api.Logs.Lines);
        Assert.DoesNotContain(api.Logs.Lines, line => line.Contains(marker, StringComparison.Ordinal));
    }
}
