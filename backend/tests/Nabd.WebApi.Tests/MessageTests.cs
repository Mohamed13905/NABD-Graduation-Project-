using System.Net;
using System.Net.Http.Headers;
using System.Text.Json;

namespace Nabd.WebApi.Tests;

public class MessageTests(ApiFixture fixture) : ChatSteps(fixture), IClassFixture<ApiFixture>
{
    private async Task<Guid> SendFileAsync(ApiClient sender, Guid? patientId = null, Guid? doctorId = null)
    {
        using var http = api.CreateClient();
        var file = new ByteArrayContent(Png);
        file.Headers.ContentType = MediaTypeHeaderValue.Parse("image/png");
        var form = new MultipartFormDataContent { { file, "file", "rash.png" } };
        if (patientId is not null) form.Add(new StringContent(patientId.ToString()!), "patientId");
        if (doctorId is not null) form.Add(new StringContent(doctorId.ToString()!), "doctorId");
        using var request = new HttpRequestMessage(Post, "/api/messages/attachments") { Content = form };
        request.Headers.Authorization = new("Bearer", sender.AccessToken);
        using var response = await http.SendAsync(request);
        var body = await response.Content.ReadAsStringAsync();
        Assert.True(response.StatusCode == HttpStatusCode.OK, body);
        return JsonDocument.Parse(body).RootElement.GetProperty("id").GetGuid();
    }

    private static async Task<int> UnreadNotificationsAsync(ApiClient user) =>
        (await user.GetAsync("/api/notifications")).GetProperty("items").EnumerateArray().Count(n => n.GetProperty("kind").GetString() == "direct_message");

    [Fact]
    public async Task Patient_and_doctor_message_each_other_live()
    {
        var c = await NewClinicAsync();
        var (patient, stranger) = (await NewPatientAsync(c, "one@example.com"), await NewPatientAsync(c, "two@example.com"));
        var patientId = (await patient.GetAsync("/api/me")).GetProperty("patientId").GetGuid();
        var strangerId = (await stranger.GetAsync("/api/me")).GetProperty("patientId").GetGuid();
        await BookAsync(c, patient, (await FreeAsync(c))[0]);

        // Only a booked visit opens a conversation.
        Assert.Equal(0, (await stranger.GetAsync("/api/messages/threads")).GetArrayLength());
        await stranger.FailsAsync(HttpStatusCode.NotFound, "message.thread_not_found", Post, "/api/messages", new { doctorId = c.DoctorId, text = "Hi" });
        await c.Doctor.FailsAsync(HttpStatusCode.NotFound, "message.thread_not_found", Post, "/api/messages", new { patientId = strangerId, text = "Hi" });
        var thread = (await patient.GetAsync("/api/messages/threads"))[0];
        Assert.Equal((c.DoctorId, JsonValueKind.Null), (thread.GetProperty("doctorId").GetGuid(), thread.GetProperty("lastMessageAt").ValueKind));
        Assert.Equal(JsonValueKind.Null, thread.GetProperty("lastMessage").ValueKind);

        var (hub, received) = await ListenAsync(c.Doctor, "chat", "MessageCreated");
        await using (hub)
        {
            await patient.FailsAsync(HttpStatusCode.BadRequest, "message.empty", Post, "/api/messages", new { doctorId = c.DoctorId, text = "  " });
            await patient.PostAsync("/api/messages", new { doctorId = c.DoctorId, text = "Is the dose right?" });
            Assert.Equal(patientId, (await NextAsync(received)).GetProperty("patientId").GetGuid());
            await patient.PostAsync("/api/messages", new { doctorId = c.DoctorId, text = "It makes me dizzy." });
        }

        // One notification until the doctor reads the thread.
        Assert.Equal(1, await UnreadNotificationsAsync(c.Doctor));
        Assert.Equal(2, (await c.Doctor.GetAsync("/api/messages/threads"))[0].GetProperty("unread").GetInt32());
        Assert.Equal("It makes me dizzy.", (await c.Doctor.GetAsync("/api/messages/threads"))[0].GetProperty("lastMessage").GetProperty("text").GetString());
        var log = await c.Doctor.GetAsync($"/api/messages?patientId={patientId}");
        Assert.Equal(["Is the dose right?", "It makes me dizzy."], log.EnumerateArray().Select(m => m.GetProperty("text").GetString()));
        // Fetching is not reading. Only the doctor can say what the doctor has read.
        Assert.Equal(2, (await c.Doctor.GetAsync("/api/messages/threads"))[0].GetProperty("unread").GetInt32());
        await c.Doctor.ExpectAsync(HttpStatusCode.NoContent, Post, "/api/chat/messages/read", new { lastReadMessageId = log[1].GetProperty("id").GetGuid() });
        Assert.Equal(0, (await c.Doctor.GetAsync("/api/messages/threads"))[0].GetProperty("unread").GetInt32());

        // The doctor answers with a photo. Both may open it, and nobody else.
        var photo = await SendFileAsync(c.Doctor, patientId: patientId);
        var answer = await c.Doctor.PostAsync("/api/messages", new { patientId, text = (string?)null, attachmentId = photo });
        Assert.Equal(("", "rash.png", true), (answer.GetProperty("text").GetString(), answer.GetProperty("attachment").GetProperty("fileName").GetString(), answer.GetProperty("isFromDoctor").GetBoolean()));
        await c.Doctor.FailsAsync(HttpStatusCode.NotFound, "attachment.not_found", Post, "/api/messages", new { patientId, attachmentId = photo });
        var preview = (await patient.GetAsync("/api/messages/threads"))[0].GetProperty("lastMessage");
        Assert.Equal(("", true, "image/png"), (preview.GetProperty("text").GetString(), preview.GetProperty("isFromDoctor").GetBoolean(), preview.GetProperty("attachment").GetProperty("contentType").GetString()));
        foreach (var (who, status) in new[] { (patient, HttpStatusCode.OK), (c.Doctor, HttpStatusCode.OK), (stranger, HttpStatusCode.NotFound) })
        {
            using var response = await who.SendAsync(Get, $"/api/files/{photo}");
            Assert.Equal(status, response.StatusCode);
        }
        Assert.Equal(1, await UnreadNotificationsAsync(patient));

        // A patient's own upload cannot be sent by someone else.
        var mine = await SendFileAsync(patient, doctorId: c.DoctorId);
        await c.Doctor.FailsAsync(HttpStatusCode.NotFound, "attachment.not_found", Post, "/api/messages", new { patientId, attachmentId = mine });
    }

    [Fact]
    public async Task Receipts_go_from_sent_to_delivered_to_read_and_only_the_recipient_moves_them()
    {
        const string delivered = "/api/chat/messages/delivered", read = "/api/chat/messages/read";
        var c = await NewClinicAsync();
        var (patient, stranger) = (await NewPatientAsync(c, "one@example.com"), await NewPatientAsync(c, "two@example.com"));
        await BookAsync(c, patient, (await FreeAsync(c))[0]);
        var patientId = (await patient.GetAsync("/api/me")).GetProperty("patientId").GetGuid();
        var log = $"/api/messages?doctorId={c.DoctorId}";
        async Task<Guid> SendAsync(string text)
        {
            var sent = await patient.PostAsync("/api/messages", new { doctorId = c.DoctorId, text });
            Assert.Equal(("sent", JsonValueKind.Null), (sent.GetProperty("status").GetString(), sent.GetProperty("readAt").ValueKind));
            return sent.GetProperty("id").GetGuid();
        }
        async Task<string[]> StatusesAsync() => (await patient.GetAsync(log)).EnumerateArray().Select(m => m.GetProperty("status").GetString()!).ToArray();
        static HashSet<Guid> Ids(JsonElement update) => update.GetProperty("messageIds").EnumerateArray().Select(i => i.GetGuid()).ToHashSet();
        Guid[] ids = [await SendAsync("One"), await SendAsync("Two"), await SendAsync("Three")];

        // Neither the sender nor anyone else can move a message forward.
        await patient.ExpectAsync(HttpStatusCode.NoContent, Post, delivered, new { messageIds = ids });
        await stranger.ExpectAsync(HttpStatusCode.NoContent, Post, delivered, new { messageIds = ids });
        await patient.FailsAsync(HttpStatusCode.NotFound, "message.not_found", Post, read, new { lastReadMessageId = ids[2] });
        await stranger.FailsAsync(HttpStatusCode.NotFound, "message.not_found", Post, read, new { lastReadMessageId = ids[2] });
        await c.Admin.ExpectAsync(HttpStatusCode.Forbidden, Post, read, new { lastReadMessageId = ids[2] });
        await api.Client(c.Slug).ExpectAsync(HttpStatusCode.Unauthorized, Post, read, new { lastReadMessageId = ids[2] });
        await c.Doctor.FailsAsync(HttpStatusCode.BadRequest, "message.too_many", Post, delivered, new { messageIds = Enumerable.Range(0, 201).Select(_ => Guid.NewGuid()) });
        Assert.Equal(["sent", "sent", "sent"], await StatusesAsync());

        var (deliveredHub, onDelivered) = await ListenAsync(patient, "chat", "MessageDelivered");
        var (readHub, onRead) = await ListenAsync(patient, "chat", "MessagesRead");
        var (strangerHub, forStranger) = await ListenAsync(stranger, "chat", "MessagesRead");

        // Named messages first, then everything still waiting.
        await c.Doctor.ExpectAsync(HttpStatusCode.NoContent, Post, delivered, new { messageIds = new[] { ids[0] } });
        Assert.Equal([ids[0]], Ids(await NextAsync(onDelivered)));
        Assert.Equal(["delivered", "sent", "sent"], await StatusesAsync());
        await c.Doctor.ExpectAsync(HttpStatusCode.NoContent, Post, delivered, new { });
        Assert.Equal(ids[1..].ToHashSet(), Ids(await NextAsync(onDelivered)));

        // Reading covers everything up to the message, and nothing after it.
        await c.Doctor.ExpectAsync(HttpStatusCode.NoContent, Post, read, new { lastReadMessageId = ids[1] });
        var update = await NextAsync(onRead);
        Assert.Equal(ids[..2].ToHashSet(), Ids(update));
        Assert.Equal($"{patientId}|{c.DoctorId}", update.GetProperty("conversationId").GetString());
        Assert.NotEqual(Guid.Empty, update.GetProperty("readByUserId").GetGuid());
        Assert.Equal(["read", "read", "delivered"], await StatusesAsync());
        var readAt = (await patient.GetAsync(log))[0].GetProperty("readAt").GetDateTime();
        Assert.Equal(readAt, update.GetProperty("readAt").GetDateTime());

        // Saying it again keeps the first time and tells nobody. The next event is for the third message.
        await c.Doctor.ExpectAsync(HttpStatusCode.NoContent, Post, read, new { lastReadMessageId = ids[1] });
        await c.Doctor.ExpectAsync(HttpStatusCode.NoContent, Post, read, new { lastReadMessageId = ids[2] });
        Assert.Equal([ids[2]], Ids(await NextAsync(onRead)));
        Assert.Equal(readAt, (await patient.GetAsync(log))[0].GetProperty("readAt").GetDateTime());
        Assert.Empty(forStranger);
        foreach (var hub in new[] { deliveredHub, readHub, strangerHub }) await hub.DisposeAsync();
    }

    private static string Cover(byte[] bytes, string type = "image/png") => $"data:{type};base64,{Convert.ToBase64String(bytes)}";

    [Fact]
    public async Task Doctors_publish_articles_with_covers_that_everyone_can_read()
    {
        var c = await NewClinicAsync();
        var article = await c.Doctor.PostAsync("/api/articles", new { specialtyKey = "cardiology", titleEn = "Healthy heart", bodyEn = "Walk every day.", cover = Cover(Png) });
        var cover = article.GetProperty("coverUrl").GetString()!;
        var preventive = await c.Doctor.PostAsync("/api/articles", new { titleAr = "النوم", bodyAr = "نم ثماني ساعات." });
        Assert.Equal((JsonValueKind.Null, "النوم"), (preventive.GetProperty("specialtyKey").ValueKind, preventive.GetProperty("titleEn").GetString()));

        // Visitors read them, and the cover opens without the clinic header, as an image tag asks for it.
        var visitor = api.Client(c.Slug);
        Assert.Equal(2, (await visitor.GetAsync("/api/articles")).GetArrayLength());
        Assert.Equal(1, (await visitor.GetAsync("/api/articles?specialtyKey=cardiology")).GetArrayLength());
        using (var http = api.CreateClient())
        {
            using var image = await http.GetAsync($"/api{cover}");
            Assert.Equal((HttpStatusCode.OK, "image/png"), (image.StatusCode, image.Content.Headers.ContentType?.MediaType));
            Assert.Equal(Png, await image.Content.ReadAsByteArrayAsync());
        }

        await c.Doctor.FailsAsync(HttpStatusCode.BadRequest, "article.specialty", Post, "/api/articles", new { specialtyKey = "dermatology", titleEn = "Skin", bodyEn = "Text" });
        await c.Doctor.FailsAsync(HttpStatusCode.BadRequest, "article.cover", Post, "/api/articles", new { titleEn = "Fake", bodyEn = "Text", cover = Cover("not a png"u8.ToArray()) });

        // Only the author changes or deletes it. A new cover gets a new address, and the old one is gone.
        var id = article.GetProperty("id").GetGuid();
        var (colleague, _) = await NewDoctorAsync(c.Slug, c.Admin, "other@example.com");
        await colleague.FailsAsync(HttpStatusCode.NotFound, "article.not_found", HttpMethod.Put, $"/api/articles/{id}", new { titleEn = "Mine now", bodyEn = "Text" });
        await colleague.FailsAsync(HttpStatusCode.NotFound, "article.not_found", HttpMethod.Delete, $"/api/articles/{id}");
        var edited = await c.Doctor.PutAsync($"/api/articles/{id}", new { specialtyKey = "cardiology", titleEn = "Healthy heart", bodyEn = "Walk 30 minutes a day.", cover = Cover([.. Png, 9]) });
        Assert.NotEqual(cover, edited.GetProperty("coverUrl").GetString());
        await visitor.ExpectAsync(HttpStatusCode.NotFound, Get, $"/api{cover}");
        var kept = await c.Doctor.PutAsync($"/api/articles/{id}", new { titleEn = "Healthy heart", bodyEn = "Walk.", cover = edited.GetProperty("coverUrl").GetString() });
        Assert.Equal(edited.GetProperty("coverUrl").GetString(), kept.GetProperty("coverUrl").GetString());

        await c.Doctor.ExpectAsync(HttpStatusCode.NoContent, HttpMethod.Delete, $"/api/articles/{id}");
        Assert.Equal(1, (await visitor.GetAsync("/api/articles")).GetArrayLength());
    }
}
