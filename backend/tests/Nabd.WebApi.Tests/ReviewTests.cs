using System.Net;
using System.Text.Json;
using Microsoft.Extensions.DependencyInjection;
using Nabd.Domain.Engagement;
using Nabd.Infrastructure.Persistence;

namespace Nabd.WebApi.Tests;

public class ReviewTests(ApiFixture fixture) : ChatSteps(fixture), IClassFixture<ApiFixture>
{
    private const string AiText = "Rest and drink water. See a doctor if it gets worse.";

    /// <summary>A conversation with an AI assessment that the patient ended, and its AI summary in place.</summary>
    private async Task<(Clinic C, ApiClient Patient, Guid Chat)> EndedAsync(string email = "one@example.com", Clinic? clinic = null)
    {
        var c = clinic ?? await NewClinicAsync();
        var patient = await NewPatientAsync(c, email);
        var chat = await StartAsync(patient);
        api.N8n.Answer(chat, "assessment", "Probably anaemia", withSource: true);
        await SayAsync(patient, chat, "I am tired all the time");
        api.N8n.Summarise(chat, new
        {
            @event = "conversation_ended", conversationId = chat, specialtyId = (await SpecialtyAsync(c)), status = "pending_doctor_review", hasAiSummary = true,
            overview = "Tired for two weeks", preliminaryAssessment = "Possible anaemia", responseForPatient = AiText,
            symptoms = new[] { "Tiredness" }, medicalHistory = Array.Empty<string>(), answers = Array.Empty<string>(), measurements = Array.Empty<string>(),
            recommendations = new[] { "Blood count" }, warningSigns = new[] { "Fainting" }, urgency = "routine", sources = Array.Empty<object>(),
        });
        await patient.PostAsync($"/api/conversations/{chat}/end");
        await api.Services.GetRequiredService<AiSummaries>().RunAsync(default);
        return (c, patient, chat);
    }

    private async Task<Guid> SpecialtyAsync(Clinic c) =>
        (await api.Client(c.Slug).GetAsync("/api/specialties")).EnumerateArray().Single(s => s.GetProperty("key").GetString() == "cardiology").GetProperty("id").GetGuid();

    private static string Version(JsonElement review) => review.GetProperty("rowVersion").GetString()!;

    [Fact]
    public async Task Doctor_sees_the_whole_item_and_only_their_own_specialty()
    {
        var (c, patient, chat) = await EndedAsync();
        // The background job may have got there first. Either way the summary is in once.
        Assert.Contains(api.N8n.SummaryRequests, r => r.GetProperty("conversationId").GetGuid() == chat);

        var list = await c.Doctor.GetAsync("/api/reviews");
        var item = Assert.Single(list.EnumerateArray());
        Assert.Equal((chat, "pending_doctor_review", "Mona Ali"), (item.GetProperty("conversationId").GetGuid(), item.GetProperty("status").GetString(), item.GetProperty("patientNameEn").GetString()));
        Assert.Equal(0, item.GetProperty("messages").GetArrayLength());

        var review = await c.Doctor.GetAsync($"/api/reviews/{chat}");
        Assert.Equal(("Tired for two weeks", "Possible anaemia", AiText), (review.GetProperty("summary").GetString(), review.GetProperty("assessment").GetString(), review.GetProperty("aiResponse").GetString()));
        Assert.Equal(["Blood count"], review.GetProperty("recommendations").EnumerateArray().Select(x => x.GetString()));
        Assert.Equal(["Fainting"], review.GetProperty("warningSigns").EnumerateArray().Select(x => x.GetString()));
        // The doctor sees the AI's assessment too, which the patient never does.
        Assert.Contains("Probably anaemia", Texts(review));
        Assert.Equal(1, review.GetProperty("sources").GetArrayLength());

        await c.Admin.PostAsync("/api/admin/specialties", new
        {
            key = "dermatology",
            details = new { nameEn = "Dermatology", descriptionEn = "Skin", icon = "Hand", module = "none", isActive = true, isBookable = true, aiEnabled = true, qdrantCollectionName = $"d{Guid.NewGuid():N}" },
        });
        await c.Admin.PostAsync("/api/admin/doctors", new
        {
            email = "skin@example.com", details = new { nameEn = "Dr Skin", titleEn = "Consultant", bioEn = "Bio", years = 5, fee = 300, specialtyKeys = new[] { "dermatology" }, isActive = true },
        });
        var other = api.Client(c.Slug);
        await other.AcceptInvitationAsync("skin@example.com");
        Assert.Equal(0, (await other.GetAsync("/api/reviews")).GetArrayLength());
        await other.FailsAsync(HttpStatusCode.NotFound, "review.not_found", Get, $"/api/reviews/{chat}");
        await other.FailsAsync(HttpStatusCode.NotFound, "review.not_found", Post, $"/api/reviews/{chat}/confirm", new { rowVersion = Version(review) });
        Assert.Equal(HttpStatusCode.Forbidden, (await patient.SendAsync(Get, "/api/reviews")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await c.Admin.SendAsync(Get, "/api/reviews")).StatusCode);
    }

    [Fact]
    public async Task Edit_keeps_the_original_and_sends_only_the_doctors_text()
    {
        var (c, patient, chat) = await EndedAsync();
        var other = await NewPatientAsync(c, "two@example.com");
        var review = await c.Doctor.GetAsync($"/api/reviews/{chat}");
        var path = $"/api/reviews/{chat}/edit";

        await c.Doctor.FailsAsync(HttpStatusCode.BadRequest, "review.response", Post, path, new { rowVersion = Version(review), response = " " });
        await c.Doctor.FailsAsync(HttpStatusCode.BadRequest, "review.unchanged", Post, path, new { rowVersion = Version(review), response = $" {AiText} " });
        await c.Doctor.FailsAsync(HttpStatusCode.Conflict, "review.stale", Post, path, new { rowVersion = Convert.ToBase64String(new byte[8]), response = "New text" });

        var (doctorHub, forDoctor) = await ListenAsync(c.Doctor, "conversations", "ReviewUpdated");
        var (patientHub, forPatient) = await ListenAsync(patient, "conversations", "ConversationStatusChanged");
        var edited = await c.Doctor.PostAsync(path, new { rowVersion = Version(review), response = "Please have a blood test this week." });
        Assert.Equal(("edited", AiText, "Please have a blood test this week."), (edited.GetProperty("status").GetString(), edited.GetProperty("aiResponse").GetString(), edited.GetProperty("editedResponse").GetString()));
        Assert.Equal("edit_ai_response", edited.GetProperty("decision").GetProperty("action").GetString());
        Assert.Equal("edited", (await NextAsync(forDoctor)).GetProperty("status").GetString());
        Assert.Equal("edited", (await NextAsync(forPatient)).GetProperty("status").GetString());

        var seen = await patient.GetAsync($"/api/conversations/{chat}");
        Assert.Equal("Please have a blood test this week.", seen.GetProperty("responseForPatient").GetString());
        Assert.DoesNotContain(AiText, seen.ToString());
        var notes = await patient.GetAsync("/api/notifications");
        var note = Assert.Single(notes.GetProperty("items").EnumerateArray());
        Assert.Equal(("conversation_reviewed", ReviewTexts.Edited, chat), (note.GetProperty("kind").GetString(), note.GetProperty("bodyEn").GetString(), note.GetProperty("conversationId").GetGuid()));
        Assert.Equal(0, (await other.GetAsync("/api/notifications")).GetProperty("items").GetArrayLength());

        await c.Doctor.FailsAsync(HttpStatusCode.Conflict, "review.not_pending", Post, $"/api/reviews/{chat}/confirm", new { rowVersion = Version(edited) });
        await doctorHub.DisposeAsync();
        await patientHub.DisposeAsync();
    }

    [Fact]
    public async Task Confirm_releases_the_ai_response_unchanged()
    {
        var (c, patient, chat) = await EndedAsync();
        var review = await c.Doctor.GetAsync($"/api/reviews/{chat}");
        var confirmed = await c.Doctor.PostAsync($"/api/reviews/{chat}/confirm", new { rowVersion = Version(review) });
        Assert.Equal(("confirmed", JsonValueKind.Null), (confirmed.GetProperty("status").GetString(), confirmed.GetProperty("editedResponse").ValueKind));
        Assert.Equal(AiText, (await patient.GetAsync($"/api/conversations/{chat}")).GetProperty("responseForPatient").GetString());
        Assert.Equal(ReviewTexts.Confirmed, (await patient.GetAsync("/api/notifications")).GetProperty("items")[0].GetProperty("bodyEn").GetString());
    }

    [Fact]
    public async Task Appointment_request_follows_booking_and_payment()
    {
        var (c, patient, chat) = await EndedAsync();
        var review = await c.Doctor.GetAsync($"/api/reviews/{chat}");
        var path = $"/api/reviews/{chat}/request-appointment";
        await c.Doctor.FailsAsync(HttpStatusCode.BadRequest, "review.reason", Post, path, new { rowVersion = Version(review), reason = "" });
        var asked = await c.Doctor.PostAsync(path, new { rowVersion = Version(review), reason = "Needs an examination" });
        Assert.Equal(("appointment_required", "Needs an examination"), (asked.GetProperty("status").GetString(), asked.GetProperty("decision").GetProperty("reason").GetString()));

        var seen = await patient.GetAsync($"/api/conversations/{chat}");
        Assert.Equal(("appointment_required", JsonValueKind.Null), (Status(seen), seen.GetProperty("responseForPatient").ValueKind));
        Assert.DoesNotContain("Needs an examination", seen.ToString());
        var note = (await patient.GetAsync("/api/notifications")).GetProperty("items")[0];
        Assert.Equal(("appointment_requested", ReviewTexts.AppointmentRequired), (note.GetProperty("kind").GetString(), note.GetProperty("bodyEn").GetString()));

        var held = await HoldAsync(c, patient, (await FreeAsync(c))[0], chat);
        Assert.Equal("appointment_pending", Status(await patient.GetAsync($"/api/conversations/{chat}")));
        var (_, order) = await CheckoutAsync(patient, held);
        Assert.Equal("appointment_pending", Status(await patient.GetAsync($"/api/conversations/{chat}")));
        await PayAsync(order);
        Assert.Equal("appointment_confirmed", Status(await patient.GetAsync($"/api/conversations/{chat}")));
        Assert.Equal("appointment_confirmed", (await c.Doctor.GetAsync($"/api/reviews/{chat}")).GetProperty("status").GetString());
    }

    [Fact]
    public async Task Summary_callback_needs_the_secret_and_is_applied_once()
    {
        var c = await NewClinicAsync();
        var patient = await NewPatientAsync(c, "one@example.com");
        var chat = await StartAsync(patient);
        await SayAsync(patient, chat, "I am tired");
        await patient.PostAsync($"/api/conversations/{chat}/end");
        var body = new
        {
            conversationId = chat, specialtyId = await SpecialtyAsync(c), hasAiSummary = true, overview = "From the callback", preliminaryAssessment = "x",
            responseForPatient = "y", urgency = "routine",
        };

        Assert.Equal(HttpStatusCode.Forbidden, (await SendAsync("wrong", "k1", body)).StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, (await SendAsync(FakeN8n.Secret, "", body)).StatusCode);
        Assert.Equal(HttpStatusCode.NoContent, (await SendAsync(FakeN8n.Secret, "k1", body)).StatusCode);
        Assert.Equal(HttpStatusCode.NoContent, (await SendAsync(FakeN8n.Secret, "k1", body with { })).StatusCode);
        Assert.Equal("From the callback", (await c.Doctor.GetAsync($"/api/reviews/{chat}")).GetProperty("summary").GetString());

        var leaked = new { conversationId = chat, specialtyId = Guid.NewGuid(), hasAiSummary = true, overview = "Other", urgency = "routine" };
        Assert.Equal(HttpStatusCode.Conflict, (await SendAsync(FakeN8n.Secret, "k2", leaked)).StatusCode);
    }

    private async Task<HttpResponseMessage> SendAsync(string secret, string key, object body)
    {
        using var http = api.CreateClient();
        using var request = new HttpRequestMessage(Post, "/api/webhooks/n8n/case-summary") { Content = System.Net.Http.Json.JsonContent.Create(body) };
        request.Headers.Add("X-NABD-Webhook-Secret", secret);
        if (key.Length > 0) request.Headers.Add("Idempotency-Key", key);
        return await http.SendAsync(request);
    }
}
