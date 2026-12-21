using System.Net;
using System.Net.Http.Headers;
using System.Text.Json;

namespace Nabd.WebApi.Tests;

public class RecordTests(ApiFixture fixture) : ChatSteps(fixture), IClassFixture<ApiFixture>
{
    private static readonly byte[] Pdf = [.. "%PDF-1.7\n"u8, 1, 2, 3, 4];

    private async Task<(HttpStatusCode Status, JsonElement Body)> SendDocumentAsync(
        ApiClient patient, byte[] bytes, string type, string kind, string? specialtyKey = null, string? note = null)
    {
        using var http = api.CreateClient();
        var file = new ByteArrayContent(bytes);
        file.Headers.ContentType = MediaTypeHeaderValue.Parse(type);
        var form = new MultipartFormDataContent { { file, "file", "result.pdf" }, { new StringContent(kind), "kind" } };
        if (specialtyKey is not null) form.Add(new StringContent(specialtyKey), "specialtyKey");
        if (note is not null) form.Add(new StringContent(note), "note");
        using var request = new HttpRequestMessage(Post, "/api/documents") { Content = form };
        request.Headers.Authorization = new("Bearer", patient.AccessToken);
        using var response = await http.SendAsync(request);
        var text = await response.Content.ReadAsStringAsync();
        return (response.StatusCode, text.Length == 0 ? default : JsonDocument.Parse(text).RootElement);
    }

    private async Task<Guid> DocumentAsync(ApiClient patient, string kind, string? specialtyKey = null, string? note = null)
    {
        var (status, body) = await SendDocumentAsync(patient, Pdf, "application/pdf", kind, specialtyKey, note);
        Assert.True(status == HttpStatusCode.OK, body.ToString());
        return body.GetProperty("id").GetGuid();
    }

    private static object Prescription(Guid patientId) => new
    {
        patientId, diagnosis = "Hypertension", notes = "Low salt",
        medications = new[] { new { name = "Amlodipine", dosage = "5 mg", frequency = "Once a day", duration = "30 days", instructions = (string?)null } },
        tests = new[] { new { name = "Lipid panel", kind = "lab" } },
    };

    [Fact]
    public async Task Doctor_opens_only_files_sent_to_their_specialty()
    {
        var c = await NewClinicAsync();
        var (patient, other) = (await NewPatientAsync(c, "one@example.com"), await NewPatientAsync(c, "two@example.com"));
        var patientId = (await patient.GetAsync("/api/me")).GetProperty("patientId").GetGuid();
        await c.Admin.PostAsync("/api/admin/specialties", new { key = "dermatology", details = new { nameEn = "Dermatology", descriptionEn = "Skin", icon = "Sun", module = "none", isActive = true, isBookable = true } });
        var colleague = await c.Admin.PostAsync("/api/admin/doctors", new
        {
            email = "skin@example.com", details = new { nameEn = "Dr Skin", titleEn = "Consultant", bioEn = "Bio", years = 5, fee = 300, specialtyKeys = new[] { "dermatology" }, isActive = true },
        });
        var skin = api.Client(c.Slug);
        await skin.AcceptInvitationAsync("skin@example.com");
        Assert.NotEqual(default, colleague);

        // A file the patient only keeps opens no door for doctors.
        var kept = await DocumentAsync(patient, "lab");
        Assert.Equal(0, (await c.Doctor.GetAsync("/api/patients")).GetProperty("total").GetInt32());
        await c.Doctor.FailsAsync(HttpStatusCode.NotFound, "patient.not_found", Post, "/api/prescriptions", Prescription(patientId));

        var sent = await DocumentAsync(patient, "radiology", "cardiology", "Pain after walking");
        Assert.Equal([sent, kept], (await patient.GetAsync("/api/documents")).EnumerateArray().Select(d => d.GetProperty("id").GetGuid()));
        Assert.Equal(1, (await c.Doctor.GetAsync("/api/patients")).GetProperty("total").GetInt32());
        var seen = await c.Doctor.GetAsync($"/api/documents?patientId={patientId}");
        Assert.Equal([sent], seen.EnumerateArray().Select(d => d.GetProperty("id").GetGuid()));
        Assert.Equal(("radiology", "cardiology", "Pain after walking"),
            (seen[0].GetProperty("kind").GetString(), seen[0].GetProperty("specialtyKey").GetString(), seen[0].GetProperty("patientNote").GetString()));
        using (var opened = await c.Doctor.SendAsync(Get, $"/api/files/{sent}")) Assert.Equal(HttpStatusCode.OK, opened.StatusCode);
        await c.Doctor.ExpectAsync(HttpStatusCode.NotFound, Get, $"/api/files/{kept}");
        await c.Doctor.FailsAsync(HttpStatusCode.BadRequest, "patient.required", Get, "/api/documents");

        // Another specialty and another patient see nothing.
        Assert.Equal(0, (await skin.GetAsync($"/api/documents?patientId={patientId}")).GetArrayLength());
        await skin.FailsAsync(HttpStatusCode.NotFound, "document.not_found", Post, $"/api/documents/{sent}/review", new { comment = "Fine" });
        Assert.Equal(0, (await other.GetAsync($"/api/documents?patientId={patientId}")).GetArrayLength());
        await other.ExpectAsync(HttpStatusCode.NotFound, Get, $"/api/files/{sent}");
        await c.Doctor.FailsAsync(HttpStatusCode.NotFound, "document.not_found", Post, $"/api/documents/{kept}/review", new { comment = "Fine" });

        await c.Doctor.FailsAsync(HttpStatusCode.BadRequest, "file.comment", Post, $"/api/documents/{sent}/review", new { comment = " " });
        await c.Doctor.PostAsync($"/api/documents/{sent}/review", new { comment = "No fracture. Rest for a week." });
        var mine = (await patient.GetAsync("/api/documents"))[0];
        Assert.Equal("No fracture. Rest for a week.", mine.GetProperty("doctorComment").GetString());
        var notice = (await patient.GetAsync("/api/notifications")).GetProperty("items")[0];
        Assert.Equal("record_updated", notice.GetProperty("kind").GetString());
        Assert.DoesNotContain("fracture", notice.ToString());
    }

    [Fact]
    public async Task Uploads_must_be_images_or_PDF_files_that_match_their_type()
    {
        var c = await NewClinicAsync();
        var patient = await NewPatientAsync(c, "one@example.com");
        Assert.Equal(HttpStatusCode.BadRequest, (await SendDocumentAsync(patient, Png, "application/pdf", "lab")).Status);
        Assert.Equal(HttpStatusCode.BadRequest, (await SendDocumentAsync(patient, Ogg, "audio/ogg", "lab")).Status);
        Assert.Equal(HttpStatusCode.BadRequest, (await SendDocumentAsync(patient, Pdf, "application/pdf", "chat_attachment")).Status);
        Assert.Equal(HttpStatusCode.BadRequest, (await SendDocumentAsync(patient, Pdf, "application/pdf", "lab", "unknown")).Status);
        Assert.Equal(HttpStatusCode.OK, (await SendDocumentAsync(patient, Png, "image/png", "document")).Status);
        Assert.Equal(HttpStatusCode.Forbidden, (await SendDocumentAsync(c.Doctor, Pdf, "application/pdf", "lab")).Status);
    }

    [Fact]
    public async Task Prescriptions_go_to_the_patient_and_no_one_else()
    {
        var c = await NewClinicAsync();
        var (patient, other) = (await NewPatientAsync(c, "one@example.com"), await NewPatientAsync(c, "two@example.com"));
        var patientId = (await patient.GetAsync("/api/me")).GetProperty("patientId").GetGuid();
        await BookAsync(c, patient, (await FreeAsync(c))[0]);

        await patient.ExpectAsync(HttpStatusCode.Forbidden, Post, "/api/prescriptions", Prescription(patientId));
        await c.Doctor.FailsAsync(HttpStatusCode.BadRequest, "prescription.empty", Post, "/api/prescriptions",
            new { patientId, diagnosis = "Check", medications = Array.Empty<object>(), tests = Array.Empty<object>() });
        await c.Doctor.FailsAsync(HttpStatusCode.BadRequest, "prescription.medication", Post, "/api/prescriptions",
            new { patientId, diagnosis = "Check", medications = new[] { new { name = "Aspirin", dosage = "", frequency = "Daily" } } });
        await c.Doctor.FailsAsync(HttpStatusCode.BadRequest, "prescription.specialty", Post, "/api/prescriptions",
            new { patientId, specialtyKey = "dermatology", diagnosis = "Check", tests = new[] { new { name = "CBC", kind = "lab" } } });

        var issued = await c.Doctor.PostAsync("/api/prescriptions", Prescription(patientId));
        Assert.Equal(("cardiology", "Dr Test"), (issued.GetProperty("specialtyKey").GetString(), issued.GetProperty("doctorNameEn").GetString()));
        var mine = await patient.GetAsync("/api/prescriptions?patientId=" + Guid.NewGuid());
        Assert.Equal(issued.GetProperty("id").GetGuid(), mine[0].GetProperty("id").GetGuid());
        Assert.Equal(("Amlodipine", "Lipid panel", "lab"),
            (mine[0].GetProperty("medications")[0].GetProperty("name").GetString(), mine[0].GetProperty("tests")[0].GetProperty("name").GetString(),
                mine[0].GetProperty("tests")[0].GetProperty("kind").GetString()));
        Assert.Equal(1, (await c.Doctor.GetAsync($"/api/prescriptions?patientId={patientId}")).GetArrayLength());
        Assert.Equal(0, (await other.GetAsync("/api/prescriptions")).GetArrayLength());
        Assert.Equal("record_updated", (await patient.GetAsync("/api/notifications")).GetProperty("items")[0].GetProperty("kind").GetString());
    }

    [Fact]
    public async Task Only_the_clinic_sets_insurance()
    {
        var c = await NewClinicAsync();
        var patient = await NewPatientAsync(c, "one@example.com");
        var patientId = (await patient.GetAsync("/api/me")).GetProperty("patientId").GetGuid();
        var policy = new { providerEn = "Misr Health", providerAr = "مصر للصحة", policyNumber = "MH-1", coveragePercent = 80, validUntil = "2030-12-31" };

        await c.Doctor.ExpectAsync(HttpStatusCode.Forbidden, HttpMethod.Put, $"/api/admin/patients/{patientId}/insurance", policy);
        await c.Admin.FailsAsync(HttpStatusCode.BadRequest, "insurance.coverage", HttpMethod.Put, $"/api/admin/patients/{patientId}/insurance", policy with { coveragePercent = 120 });
        await c.Admin.PutAsync($"/api/admin/patients/{patientId}/insurance", policy);
        var insurance = (await patient.GetAsync("/api/profile")).GetProperty("insurance");
        Assert.Equal(("MH-1", 80), (insurance.GetProperty("policyNumber").GetString(), insurance.GetProperty("coveragePercent").GetInt32()));

        await c.Admin.ExpectAsync(HttpStatusCode.OK, HttpMethod.Delete, $"/api/admin/patients/{patientId}/insurance");
        Assert.Equal(JsonValueKind.Null, (await patient.GetAsync("/api/profile")).GetProperty("insurance").ValueKind);
        await c.Admin.ExpectAsync(HttpStatusCode.NotFound, HttpMethod.Delete, $"/api/admin/patients/{Guid.NewGuid()}/insurance");
    }
}
