using System.Net;
using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Nabd.Domain.Conversations;
using Nabd.Domain.Engagement;
using Nabd.Infrastructure.Ai;
using Nabd.Infrastructure.Persistence;

namespace Nabd.WebApi.Tests;

public abstract class ChatSteps(ApiFixture fixture) : BookingSteps(fixture)
{
    private protected static readonly byte[] Png = [0x89, (byte)'P', (byte)'N', (byte)'G', 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3, 4, 5];
    private protected static readonly byte[] Ogg = [.. "OggS"u8, 0, 2, 0, 0, 0, 0, 0, 0, 7];

    private protected static async Task<Guid> StartAsync(ApiClient patient, string language = "en") =>
        (await patient.PostAsync("/api/conversations", new { specialtyKey = "cardiology", language })).GetProperty("id").GetGuid();

    private protected static Task<JsonElement> SayAsync(ApiClient patient, Guid chat, string? text, Guid? attachmentId = null, Guid? id = null) =>
        patient.PostAsync($"/api/conversations/{chat}/messages", new { clientMessageId = id ?? Guid.NewGuid(), text, attachmentId });

    private protected static string[] Texts(JsonElement conversation) =>
        [.. conversation.GetProperty("messages").EnumerateArray().Select(m => m.GetProperty("text").GetString() ?? "")];

    private protected static string? Status(JsonElement conversation) => conversation.GetProperty("status").GetString();

    private protected async Task<(HttpStatusCode Status, JsonElement Body)> UploadAsync(ApiClient patient, Guid chat, byte[] bytes, string type, string name = "photo.png")
    {
        using var http = api.CreateClient();
        var file = new ByteArrayContent(bytes);
        file.Headers.ContentType = MediaTypeHeaderValue.Parse(type);
        using var request = new HttpRequestMessage(Post, $"/api/conversations/{chat}/attachments") { Content = new MultipartFormDataContent { { file, "file", name } } };
        request.Headers.Authorization = new("Bearer", patient.AccessToken);
        using var response = await http.SendAsync(request);
        return (response.StatusCode, JsonDocument.Parse(await response.Content.ReadAsStringAsync()).RootElement);
    }

    private protected async Task<Guid> UploadedAsync(ApiClient patient, Guid chat, byte[] bytes, string type)
    {
        var (status, body) = await UploadAsync(patient, chat, bytes, type);
        Assert.True(status == HttpStatusCode.OK, body.ToString());
        return body.GetProperty("id").GetGuid();
    }
}

public class ChatTests(ApiFixture fixture) : ChatSteps(fixture), IClassFixture<ApiFixture>
{
    [Fact]
    public async Task Patient_chats_and_the_assessment_stays_hidden()
    {
        var c = await NewClinicAsync();
        var (patient, stranger) = (await NewPatientAsync(c, "one@example.com"), await NewPatientAsync(c, "two@example.com"));
        await patient.FailsAsync(HttpStatusCode.NotFound, "specialty.not_found", Post, "/api/conversations", new { specialtyKey = "unknown" });
        var chat = await StartAsync(patient);
        Assert.Equal(0, (await patient.GetAsync("/api/conversations")).GetArrayLength());

        var messageId = Guid.NewGuid();
        var sent = await SayAsync(patient, chat, "I feel tired", id: messageId);
        Assert.True(sent.GetProperty("aiAvailable").GetBoolean());
        Assert.Equal(["I feel tired", "Since when?"], Texts(sent.GetProperty("conversation")));
        // Sending it again changes nothing and does not ask the AI again.
        Assert.Equal(["I feel tired", "Since when?"], Texts((await SayAsync(patient, chat, "I feel tired", id: messageId)).GetProperty("conversation")));

        // n8n gets ids and the locked collection, and nothing that names the patient.
        var request = Assert.Single(api.N8n.For(chat));
        Assert.Equal(["conversationId", "language", "media", "message", "messageId", "patientId", "qdrantCollectionName", "specialtyId", "specialtyName"],
            request.EnumerateObject().Select(p => p.Name).Order());
        var specialty = await api.InClinicAsync(c.Id, db => db.Specialties.SingleAsync());
        Assert.Equal((specialty.Id, specialty.QdrantCollectionName), (request.GetProperty("specialtyId").GetGuid(), request.GetProperty("qdrantCollectionName").GetString()));
        Assert.DoesNotContain("Mona", request.ToString());
        Assert.DoesNotContain("example.com", request.ToString());

        api.N8n.Answer(chat, "assessment", "Probably anaemia", "urgent", withSource: true);
        var assessed = await SayAsync(patient, chat, "Two weeks");
        Assert.True(assessed.GetProperty("conversation").GetProperty("hasAssessment").GetBoolean());
        Assert.DoesNotContain("anaemia", assessed.ToString());
        Assert.DoesNotContain("anaemia", (await patient.GetAsync($"/api/conversations/{chat}")).ToString());

        await stranger.FailsAsync(HttpStatusCode.NotFound, "conversation.not_found", Get, $"/api/conversations/{chat}");
        await stranger.FailsAsync(HttpStatusCode.NotFound, "conversation.not_found", Post, $"/api/conversations/{chat}/messages", new { clientMessageId = Guid.NewGuid(), text = "x" });
        await stranger.FailsAsync(HttpStatusCode.NotFound, "conversation.not_found", Post, $"/api/conversations/{chat}/end");
        Assert.Equal(HttpStatusCode.Forbidden, (await c.Doctor.SendAsync(Get, $"/api/conversations/{chat}")).StatusCode);
        await patient.FailsAsync(HttpStatusCode.BadRequest, "message.empty", Post, $"/api/conversations/{chat}/messages", new { clientMessageId = Guid.NewGuid(), text = " " });
        await patient.FailsAsync(HttpStatusCode.BadRequest, "message.length", Post, $"/api/conversations/{chat}/messages", new { clientMessageId = Guid.NewGuid(), text = new string('x', 4001) });

        var (hub, updates) = await ListenAsync(patient, "conversations", "ConversationStatusChanged");
        var ended = await patient.PostAsync($"/api/conversations/{chat}/end");
        Assert.Equal("pending_doctor_review", Status(ended));
        Assert.Equal("pending_doctor_review", (await NextAsync(updates)).GetProperty("status").GetString());
        Assert.Equal(JsonValueKind.Null, ended.GetProperty("responseForPatient").ValueKind);
        await patient.FailsAsync(HttpStatusCode.Conflict, "conversation.ended", Post, $"/api/conversations/{chat}/messages", new { clientMessageId = Guid.NewGuid(), text = "more" });
        await patient.FailsAsync(HttpStatusCode.Conflict, "conversation.ended", Post, $"/api/conversations/{chat}/end");
        Assert.Equal(1, (await patient.GetAsync("/api/conversations")).GetArrayLength());
        await hub.DisposeAsync();
    }

    [Fact]
    public async Task Message_survives_an_ai_failure_and_reaches_the_ai_later()
    {
        var c = await NewClinicAsync();
        var patient = await NewPatientAsync(c, "one@example.com");
        var chat = await StartAsync(patient);
        Assert.Equal(HttpStatusCode.BadRequest, (await patient.SendAsync(Post, $"/api/conversations/{chat}/messages", new { text = "no id" })).StatusCode);
        await patient.FailsAsync(HttpStatusCode.BadRequest, "conversation.empty", Post, $"/api/conversations/{chat}/end");

        // Every kind of failure gives the same calm answer, and the message is kept.
        Func<JsonElement, Task<HttpResponseMessage>>[] failures =
        [
            _ => Task.FromResult(new HttpResponseMessage(HttpStatusCode.BadGateway)),
            _ => throw new HttpRequestException("offline"),
            _ => throw new TaskCanceledException("too slow"),
            _ => Task.FromResult(new HttpResponseMessage(HttpStatusCode.OK) { Content = new StringContent("<html>", Encoding.UTF8, "text/html") }),
            _ => Task.FromResult(new HttpResponseMessage(HttpStatusCode.OK) { Content = new StringContent("{}", Encoding.UTF8, "application/json") }),
            r => Task.FromResult(FakeN8n.Reply(r, "something_new", "Hi")),
            r => Task.FromResult(FakeN8n.Reply(r, "assessment", "Invented")),
            r => Task.FromResult(FakeN8n.Reply(r, "question", "Leaked", sourceSpecialty: Guid.NewGuid())),
        ];
        var id = Guid.NewGuid();
        foreach (var failure in failures)
        {
            api.N8n.Answer(chat, failure);
            var failed = await SayAsync(patient, chat, "I take warfarin", id: id);
            Assert.False(failed.GetProperty("aiAvailable").GetBoolean());
            Assert.Equal(["I take warfarin"], Texts(failed.GetProperty("conversation")));
        }

        api.N8n.Answer(chat, "question", "Any bruises?");
        var sent = await SayAsync(patient, chat, "And I feel dizzy");
        Assert.Equal("I take warfarin\nAnd I feel dizzy", api.N8n.For(chat)[^1].GetProperty("message").GetString());
        Assert.Equal(["I take warfarin", "And I feel dizzy", "Any bruises?"], Texts(sent.GetProperty("conversation")));
        await SayAsync(patient, chat, "No");
        Assert.Equal("No", api.N8n.For(chat)[^1].GetProperty("message").GetString());
    }

    [Fact]
    public async Task Late_reply_and_parallel_retries_do_not_break_the_transcript()
    {
        var c = await NewClinicAsync();
        var patient = await NewPatientAsync(c, "one@example.com");

        // The patient double-clicks: one message and one reply are stored.
        var chat = await StartAsync(patient);
        var id = Guid.NewGuid();
        await Task.WhenAll(Enumerable.Range(0, 4).Select(_ => SayAsync(patient, chat, "Hello", id: id)));
        Assert.Equal(["Hello", "Since when?"], Texts(await patient.GetAsync($"/api/conversations/{chat}")));

        // The patient ends the chat while the AI is still writing.
        var late = await StartAsync(patient);
        var (asked, finish) = (new TaskCompletionSource(), new TaskCompletionSource());
        api.N8n.Answer(late, async r =>
        {
            asked.SetResult();
            await finish.Task;
            return FakeN8n.Reply(r, "question", "Too late");
        });
        var sending = SayAsync(patient, late, "Hello");
        await asked.Task.WaitAsync(TimeSpan.FromSeconds(20));
        await patient.PostAsync($"/api/conversations/{late}/end");
        finish.SetResult();
        var sent = (await sending).GetProperty("conversation");
        Assert.Equal(("pending_doctor_review", 1), (Status(sent), Texts(sent).Length));
    }

    [Fact]
    public async Task Attachments_are_checked_private_and_sent_to_the_ai_only_when_it_can_read_them()
    {
        var c = await NewClinicAsync();
        var (patient, stranger) = (await NewPatientAsync(c, "one@example.com"), await NewPatientAsync(c, "two@example.com"));
        var chat = await StartAsync(patient);
        async Task Refused(byte[] bytes, string type, string code)
        {
            var (status, body) = await UploadAsync(patient, chat, bytes, type);
            Assert.Equal((HttpStatusCode.BadRequest, code), (status, body.GetProperty("code").GetString()));
        }

        await Refused("<script>alert(1)</script>"u8.ToArray(), "image/png", "file.type");
        await Refused("<script>alert(1)</script>"u8.ToArray(), "text/html", "file.type");
        await Refused([], "image/png", "file.size");
        await Refused([.. Png, .. new byte[10 * 1024 * 1024]], "image/png", "file.size");
        Assert.Equal(HttpStatusCode.NotFound, (await UploadAsync(stranger, chat, Png, "image/png")).Status);

        var photo = await UploadedAsync(patient, chat, Png, "image/png");
        var strangerChat = await StartAsync(stranger);
        await stranger.FailsAsync(HttpStatusCode.NotFound, "attachment.not_found", Post, $"/api/conversations/{strangerChat}/messages", new { clientMessageId = Guid.NewGuid(), attachmentId = photo });
        var sent = await SayAsync(patient, chat, null, photo);
        var media = api.N8n.For(chat)[^1].GetProperty("media");
        Assert.Equal(("image", "image/png"), (media.GetProperty("type").GetString(), media.GetProperty("mimeType").GetString()));
        Assert.Equal(Png, media.GetProperty("base64").GetBytesFromBase64());
        Assert.Equal("photo.png", sent.GetProperty("conversation").GetProperty("messages")[0].GetProperty("attachment").GetProperty("fileName").GetString());
        await patient.FailsAsync(HttpStatusCode.NotFound, "attachment.not_found", Post, $"/api/conversations/{chat}/messages", new { clientMessageId = Guid.NewGuid(), attachmentId = photo });

        await SayAsync(patient, chat, null, await UploadedAsync(patient, chat, Ogg, "audio/ogg;codecs=opus"));
        Assert.Equal("voice", api.N8n.For(chat)[^1].GetProperty("media").GetProperty("type").GetString());
        await SayAsync(patient, chat, "My report", await UploadedAsync(patient, chat, "%PDF-1.7 report"u8.ToArray(), "application/pdf"));
        var report = api.N8n.For(chat)[^1];
        Assert.Equal(JsonValueKind.Null, report.GetProperty("media").ValueKind);
        Assert.Equal("My report\n(The patient attached a file that only the doctor can open.)", report.GetProperty("message").GetString());

        using var download = await patient.SendAsync(Get, $"/api/files/{photo}");
        Assert.Equal(Png, await download.Content.ReadAsByteArrayAsync());
        Assert.Equal("attachment", download.Content.Headers.ContentDisposition!.DispositionType);
        Assert.Equal("nosniff", download.Headers.GetValues("X-Content-Type-Options").Single());
        await stranger.FailsAsync(HttpStatusCode.NotFound, "file.not_found", Get, $"/api/files/{photo}");
        // The doctor may open it once the chat has ended.
        await c.Doctor.FailsAsync(HttpStatusCode.NotFound, "file.not_found", Get, $"/api/files/{photo}");
        await patient.PostAsync($"/api/conversations/{chat}/end");
        Assert.Equal(HttpStatusCode.OK, (await c.Doctor.SendAsync(Get, $"/api/files/{photo}")).StatusCode);
        Assert.Equal(HttpStatusCode.Conflict, (await UploadAsync(patient, chat, Png, "image/png")).Status);
    }

    [Fact]
    public async Task One_person_cannot_flood_the_chat()
    {
        var c = await NewClinicAsync();
        var (patient, other) = (await NewPatientAsync(c, "one@example.com"), await NewPatientAsync(c, "two@example.com"));
        var answers = new List<HttpStatusCode>();
        for (var i = 0; i < 61; i++) answers.Add((await patient.SendAsync(Post, "/api/conversations", new { specialtyKey = "unknown" })).StatusCode);
        Assert.Contains(HttpStatusCode.TooManyRequests, answers);
        await StartAsync(other);
    }

    [Theory]
    [InlineData("", "", true)]
    [InlineData("https://me.app.n8n.cloud", "s", true)]
    [InlineData("http://localhost:5678", "s", true)]
    [InlineData("http://n8n.example.com", "s", false)]
    [InlineData("https://me.app.n8n.cloud", "", false)]
    [InlineData("", "s", false)]
    [InlineData("me.app.n8n.cloud", "s", false)]
    public void Half_an_n8n_setup_is_refused(string url, string secret, bool valid) =>
        Assert.Equal(valid, new N8nSettings { BaseUrl = url, WebhookSecret = secret }.IsValid);
}

public class EmergencyTests(ApiFixture fixture) : ChatSteps(fixture), IClassFixture<ApiFixture>
{
    [Fact]
    public async Task Emergency_is_found_without_the_ai_and_alerts_staff_twice()
    {
        var c = await NewClinicAsync();
        var (colleague, colleagueId) = await NewDoctorAsync(c.Slug, c.Admin, "colleague@example.com");
        await api.InClinicAsync(c.Id, async db =>
        {
            // A doctor of another specialty must not hear about it.
            var other = Domain.Tests.Samples.Specialty("ent", $"c{Guid.NewGuid():N}");
            db.Add(other);
            var doctor = await db.Doctors.Include(d => d.Specialties).SingleAsync(d => d.Id == colleagueId);
            doctor.RemoveSpecialty(doctor.Specialties.Single().SpecialtyId);
            doctor.AssignSpecialty(other);
            return await db.SaveChangesAsync();
        });
        var patient = await NewPatientAsync(c, "one@example.com");
        var chat = await StartAsync(patient, "ar");
        api.N8n.Answer(chat, HttpStatusCode.ServiceUnavailable);
        var (doctorHub, doctorHears) = await ListenAsync(c.Doctor, "conversations", "EmergencyRaised");
        var (adminHub, adminHears) = await ListenAsync(c.Admin, "conversations", "EmergencyRaised");
        var (otherHub, otherHears) = await ListenAsync(colleague, "conversations", "EmergencyRaised");

        var sent = await SayAsync(patient, chat, "عندي ألم شديد في الصدر من ساعة");
        var conversation = sent.GetProperty("conversation");
        Assert.Equal(("pending_doctor_review", true), (Status(conversation), conversation.GetProperty("isEmergency").GetBoolean()));
        Assert.Contains("123", Texts(conversation)[^1]);
        Assert.Equal("emergency_guidance", conversation.GetProperty("messages")[1].GetProperty("kind").GetString());
        Assert.Empty(api.N8n.For(chat));
        foreach (var hears in new[] { doctorHears, adminHears })
        {
            var alert = await NextAsync(hears);
            Assert.Equal(["conversationId"], alert.EnumerateObject().Select(p => p.Name));
            Assert.Equal(chat, alert.GetProperty("conversationId").GetGuid());
        }

        Assert.Empty(otherHears);
        Assert.Equal(0, (await colleague.GetAsync("/api/emergencies")).GetArrayLength());
        Assert.Equal(0, (await colleague.GetAsync("/api/notifications")).GetProperty("unread").GetInt32());
        await colleague.FailsAsync(HttpStatusCode.NotFound, "conversation.not_found", Post, $"/api/emergencies/{chat}/acknowledge");
        Assert.Equal(HttpStatusCode.Forbidden, (await patient.SendAsync(Get, "/api/emergencies")).StatusCode);
        foreach (var staff in new[] { c.Doctor, c.Admin })
        {
            var notification = (await staff.GetAsync("/api/notifications")).GetProperty("items")[0];
            Assert.Equal("emergency_alert", notification.GetProperty("kind").GetString());
            var listed = Assert.Single((await staff.GetAsync("/api/emergencies")).EnumerateArray());
            Assert.Equal(("Mona Ali", "+201000000001"), (listed.GetProperty("patientNameEn").GetString(), listed.GetProperty("patientPhone").GetString()));
            Assert.Equal("ألم في الصدر", listed.GetProperty("warningSigns")[0].GetString());
        }

        // Nobody answers for five minutes: the admins get one more alert, and one email without any details.
        var escalation = api.Services.GetRequiredService<EmergencyEscalation>();
        await escalation.RunAsync(default);
        Task<int> Alerts() => api.InClinicAsync(c.Id, db => db.Notifications.CountAsync(n => n.Kind == NotificationKind.EmergencyAlert && n.ConversationId == chat));
        Assert.Equal(2, await Alerts());
        int Emails() => api.Emails.Sent.Count(m => m.To == "admin@example.com" && m.Subject.StartsWith("NABD: urgent"));
        var emailsBefore = Emails();
        api.Clock.Offset = TimeSpan.FromMinutes(6);
        try
        {
            await escalation.RunAsync(default);
            await escalation.RunAsync(default);
            for (var i = 0; i < 100 && await Alerts() < 3; i++) await Task.Delay(50);
            Assert.Equal(3, await Alerts());
            Assert.Equal(1, Emails() - emailsBefore);
            var email = api.Emails.Sent.Last(m => m.Subject.StartsWith("NABD: urgent"));
            Assert.DoesNotContain("Mona", email.Body);
            Assert.DoesNotContain("صدر", email.Body);

            var (ackHub, adminSees) = await ListenAsync(c.Admin, "conversations", "EmergencyAcknowledged");
            await c.Doctor.ExpectAsync(HttpStatusCode.NoContent, Post, $"/api/emergencies/{chat}/acknowledge");
            await c.Doctor.ExpectAsync(HttpStatusCode.NoContent, Post, $"/api/emergencies/{chat}/acknowledge");
            await NextAsync(adminSees);
            var answered = (await c.Admin.GetAsync("/api/emergencies"))[0];
            Assert.Equal("Dr Test", answered.GetProperty("acknowledgedByEn").GetString());
            // Answering an alert is not a review decision.
            Assert.Equal("pending_doctor_review", Status(await patient.GetAsync($"/api/conversations/{chat}")));
            await ackHub.DisposeAsync();
        }
        finally
        {
            api.Clock.Offset = TimeSpan.Zero;
        }

        foreach (var hub in new[] { doctorHub, adminHub, otherHub }) await hub.DisposeAsync();
    }

    [Fact]
    public async Task Emergency_found_by_the_ai_shows_only_NABDs_own_advice()
    {
        var c = await NewClinicAsync();
        var patient = await NewPatientAsync(c, "one@example.com");

        // A voice note, which only the AI can read. Its other content is unusable, but the emergency still counts.
        var chat = await StartAsync(patient);
        api.N8n.Answer(chat, "emergency_guidance", "Take two aspirins", "emergency", sourceSpecialty: Guid.NewGuid(), signs: ["Chest pain"]);
        var sent = (await SayAsync(patient, chat, null, await UploadedAsync(patient, chat, Ogg, "audio/ogg"))).GetProperty("conversation");
        Assert.True(sent.GetProperty("isEmergency").GetBoolean());
        Assert.Equal(EmergencyRules.Guidance.En, Texts(sent)[^1]);
        Assert.DoesNotContain("aspirin", sent.ToString());
        Assert.Equal("Chest pain", (await c.Doctor.GetAsync("/api/emergencies"))[0].GetProperty("warningSigns")[0].GetString());
        // Answered, so that it does not send a second alert during the other test.
        await c.Doctor.ExpectAsync(HttpStatusCode.NoContent, Post, $"/api/emergencies/{chat}/acknowledge");

        // Very high blood pressure is urgent, not an emergency, and the AI cannot lower it.
        var urgent = await StartAsync(patient);
        Assert.Equal("in_progress", Status((await SayAsync(patient, urgent, "My pressure is 185/115")).GetProperty("conversation")));
        Assert.Equal(Urgency.Urgent, await api.InClinicAsync(c.Id, db => db.Conversations.Where(x => x.Id == urgent).Select(x => x.Urgency).SingleAsync()));
    }
}
