using System.Collections.Concurrent;
using System.Net;
using System.Text.Json;
using Microsoft.AspNetCore.Http.Connections;
using Microsoft.AspNetCore.SignalR.Client;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;
using Nabd.Application;
using Nabd.Application.Appointments;
using Nabd.Domain.Appointments;
using Nabd.Domain.Conversations;
using Nabd.Domain.Tests;
using Nabd.Infrastructure.Payments;
using Nabd.Infrastructure.Persistence;

namespace Nabd.WebApi.Tests;

public class QueueTests(ApiFixture fixture) : BookingSteps(fixture), IClassFixture<ApiFixture>
{
    [Fact]
    public async Task Conversation_status_follows_the_booking()
    {
        var c = await NewClinicAsync();
        var (patient, other) = (await NewPatientAsync(c, "one@example.com"), await NewPatientAsync(c, "two@example.com"));
        var patientId = (await patient.GetAsync("/api/me")).GetProperty("patientId").GetGuid();
        var chat = await api.InClinicAsync(c.Id, async db =>
        {
            var doctor = await db.Doctors.Include(d => d.Specialties).SingleAsync();
            var conversation = Samples.Pending(await db.Specialties.SingleAsync(), patientId);
            Assert.True(conversation.RequestAppointment(doctor, "Needs an examination", DateTime.UtcNow).IsSuccess);
            db.Add(conversation);
            await db.SaveChangesAsync();
            return conversation.Id;
        });
        Task<ConversationStatus> Status() => api.InClinicAsync(c.Id, db => db.Conversations.Where(x => x.Id == chat).Select(x => x.Status).SingleAsync());

        var free = await FreeAsync(c);
        await other.FailsAsync(HttpStatusCode.NotFound, "conversation.not_found", Post, "/api/appointments/hold", Booking(c, free[0], chat));
        await HoldAsync(c, patient, free[0], chat);
        Assert.Equal(ConversationStatus.AppointmentPending, await Status());
        // Choosing another time keeps the link, and giving up the hold asks for a booking again.
        var id = await HoldAsync(c, patient, free[1], chat);
        Assert.Equal(ConversationStatus.AppointmentPending, await Status());
        await patient.PostAsync($"/api/appointments/{id}/cancel", new { });
        Assert.Equal(ConversationStatus.AppointmentRequired, await Status());
        id = await HoldAsync(c, patient, free[2], chat);
        await PayAsync((await CheckoutAsync(patient, id)).Order);
        Assert.Equal(ConversationStatus.AppointmentConfirmed, await Status());
        await patient.FailsAsync(HttpStatusCode.Conflict, "conversation.no_appointment_request", Post, "/api/appointments/hold", Booking(c, free[3], chat));
        await patient.PostAsync($"/api/appointments/{id}/cancel", new { });
        Assert.Equal(ConversationStatus.AppointmentRequired, await Status());
    }

    [Fact]
    public async Task Queue_runs_in_order_and_shows_patients_only_their_own_place()
    {
        var c = await NewClinicAsync();
        var patients = await Task.WhenAll(Enumerable.Range(0, 3).Select(i => NewPatientAsync(c, $"p{i}@example.com")));
        var free = await FreeAsync(c);
        var (one, two) = (await BookAsync(c, patients[0], free[0]), await BookAsync(c, patients[1], free[1]));
        var far = await BookAsync(c, patients[2], free[4]);
        await patients[2].FailsAsync(HttpStatusCode.Conflict, "queue.too_early", Post, "/api/queue/check-in", new { appointmentId = far });
        await patients[0].FailsAsync(HttpStatusCode.NotFound, "appointment.not_found", Post, "/api/queue/check-in", new { appointmentId = two });
        await c.Doctor.FailsAsync(HttpStatusCode.Conflict, "queue.empty", Post, "/api/queue/next", new { });

        // Arriving at the same moment still gives two different numbers, and checking in twice gives the same one.
        var tickets = await Task.WhenAll(new[] { one, two, one }.Select(id => c.Admin.PostAsync("/api/queue/check-in", new { appointmentId = id })));
        Assert.Equal(tickets[0].GetGuid(), tickets[2].GetGuid());
        var line = await c.Doctor.GetAsync("/api/queue");
        Assert.Equal([1, 2], line.EnumerateArray().Select(t => t.GetProperty("number").GetInt32()));
        await c.Admin.FailsAsync(HttpStatusCode.BadRequest, "queue.doctor", Get, "/api/queue");
        Assert.Equal(2, (await c.Admin.GetAsync($"/api/queue?doctorId={c.DoctorId}")).GetArrayLength());

        var second = line[1].GetProperty("patientId").GetGuid() == (await patients[1].GetAsync("/api/me")).GetProperty("patientId").GetGuid() ? patients[1] : patients[0];
        var (firstTicket, secondTicket, firstVisit) = (line[0].GetProperty("id").GetGuid(), line[1].GetProperty("id").GetGuid(), line[0].GetProperty("appointmentId").GetGuid());
        async Task<(string?, int, int?)> Place()
        {
            var mine = (await second.GetAsync("/api/queue/mine"))[0];
            Assert.False(mine.TryGetProperty("patientNameEn", out _));
            var serving = mine.GetProperty("servingNumber");
            return (mine.GetProperty("status").GetString(), mine.GetProperty("ahead").GetInt32(), serving.ValueKind == JsonValueKind.Null ? null : serving.GetInt32());
        }

        Assert.Equal(("waiting", 1, null), await Place());
        var (hub, updates) = await ListenAsync(second, "queue", "QueueUpdated");
        var (awayHub, forAway) = await ListenAsync(patients[2], "queue", "QueueUpdated");
        await c.Doctor.ExpectAsync(HttpStatusCode.NoContent, Post, "/api/queue/next", new { });
        var update = await NextAsync(updates);
        Assert.Equal(["branchId", "day", "doctorId"], update.EnumerateObject().Select(p => p.Name).Order());
        Assert.Equal(("waiting", 1, 1), await Place());

        await c.Doctor.FailsAsync(HttpStatusCode.Conflict, "queue.busy", Post, "/api/queue/next", new { });
        await c.Admin.FailsAsync(HttpStatusCode.Conflict, "queue.busy", Post, $"/api/queue/{secondTicket}/call");
        await c.Admin.FailsAsync(HttpStatusCode.Conflict, "appointment.in_queue", Post, $"/api/appointments/{firstVisit}/cancel", new { });
        await c.Doctor.ExpectAsync(HttpStatusCode.NoContent, Post, $"/api/queue/{firstTicket}/finish");
        Assert.Equal("completed", await StatusAsync(c.Doctor, firstVisit));
        await c.Doctor.ExpectAsync(HttpStatusCode.NoContent, Post, $"/api/queue/{secondTicket}/skip");
        await c.Doctor.FailsAsync(HttpStatusCode.Conflict, "queue.empty", Post, "/api/queue/next", new { });
        await c.Doctor.ExpectAsync(HttpStatusCode.NoContent, Post, $"/api/queue/{secondTicket}/call");
        Assert.Equal(("in_consultation", 0, 2), await Place());
        Assert.Empty(forAway);

        // The patient whose visit just ended still hears about it, so their screen can show it is done.
        await Task.Delay(300);
        updates.Clear();
        await c.Doctor.ExpectAsync(HttpStatusCode.NoContent, Post, $"/api/queue/{secondTicket}/finish");
        await NextAsync(updates);
        Assert.Equal("done", (await Place()).Item1);

        var (colleague, _) = await NewDoctorAsync(c.Slug, c.Admin, "colleague@example.com");
        await colleague.FailsAsync(HttpStatusCode.NotFound, "queue.not_found", Post, $"/api/queue/{firstTicket}/finish");
        Assert.Equal(0, (await colleague.GetAsync($"/api/queue?doctorId={c.DoctorId}")).GetArrayLength());
        await c.Doctor.FailsAsync(HttpStatusCode.Conflict, "appointment.not_started", Post, $"/api/appointments/{far}/no-show");
        await c.Doctor.PostAsync($"/api/appointments/{far}/complete");
        await hub.DisposeAsync();
        await awayHub.DisposeAsync();
    }

    [Fact]
    public async Task Hubs_need_a_token_and_only_hubs_take_it_from_the_address()
    {
        var c = await NewClinicAsync();
        using var http = api.CreateClient();
        foreach (var hub in new[] { "queue", "notifications", "conversations" })
        {
            Assert.Equal(HttpStatusCode.Unauthorized, (await http.PostAsync($"/hubs/{hub}/negotiate?negotiateVersion=1", null)).StatusCode);
            Assert.Equal(HttpStatusCode.OK, (await http.PostAsync($"/hubs/{hub}/negotiate?negotiateVersion=1&access_token={c.Admin.AccessToken}", null)).StatusCode);
        }

        Assert.Equal(HttpStatusCode.Unauthorized, (await http.GetAsync($"/api/me?access_token={c.Admin.AccessToken}")).StatusCode);
    }

    [Fact]
    public void Signature_matches_the_example_in_Paymobs_documentation()
    {
        const string documented = "1000002024-06-13T11:33:44.592345EGPfalsefalse1920364654097558truefalsefalsefalsetruefalse217503754302852false2346MasterCardcardtrue";
        var settings = new PaymobSettings
        {
            SecretKey = "s", PublicKey = "p", HmacSecret = "h", CallbackUrl = "https://example.com/c", RedirectUrl = "https://example.com/r", IntegrationIds = new() { Card = 4097558 },
        };
        var reader = new PaymobCallbackReader(Options.Create(settings));
        JsonElement Transaction(string id, string integration) => JsonDocument.Parse($$$"""
            {"id":{{{id}}},"pending":false,"amount_cents":100000,"success":true,"is_auth":false,"is_capture":false,"is_standalone_payment":true,"is_voided":false,
             "is_refunded":false,"is_3d_secure":true,"integration_id":{{{integration}}},"has_parent_transaction":false,"order":{"id":217503754},"created_at":"2024-06-13T11:33:44.592345",
             "currency":"EGP","source_data":{"pan":"2346","type":"card","sub_type":"MasterCard"},"error_occured":false,"owner":302852}
            """).RootElement;
        var signature = FakePaymob.Sign("h", documented);
        var read = reader.Read(Transaction("192036465", "4097558"), signature);
        Assert.Equal(("217503754", "192036465", 100000L, true), (read.Value.OrderId, read.Value.TransactionId, read.Value.MinorUnits, read.Value.Success));

        // The joined text is the same when digits move between two fields, so the signature alone would accept this.
        Samples.Fails(reader.Read(Transaction("1920364654", "097558".TrimStart('0')), signature), "webhook.signature");
        Samples.Fails(reader.Read(Transaction("19203646540", "97558"), signature), "webhook.payload");
    }

    [Fact]
    public async Task Times_that_do_not_exist_when_the_clocks_change_are_not_offered()
    {
        var (_, clinicId, admin) = await api.NewClinicAsync();
        await admin.PostAsync("/api/admin/specialties", new { key = "cardiology", details = new { nameEn = "C", descriptionEn = "H", icon = "Heart", module = "none", isActive = true, isBookable = true, aiEnabled = false } });
        var branch = (await admin.PostAsync("/api/admin/branches", new { nameEn = "Main", addressEn = "St", phone = "+201111111111", isActive = true })).GetProperty("id").GetGuid();
        var doctor = (await admin.PostAsync("/api/admin/doctors", new
        {
            email = "doctor@example.com", details = new { nameEn = "Dr", titleEn = "T", bioEn = "B", years = 5, fee = 1, specialtyKeys = new[] { "cardiology" }, isActive = true },
        })).GetProperty("id").GetGuid();
        await admin.PostAsync($"/api/admin/doctors/{doctor}/schedules", new { branchId = branch, day = "friday", startTime = "00:00", endTime = "02:00", slotMinutes = 30 });

        // Cairo moves from 00:00 to 01:00 on 30 April 2027.
        var starts = await api.Services.GetRequiredService<TenantRunner>().RunAsync(clinicId, async s =>
        {
            var clock = new TestClock { Offset = new DateTimeOffset(2027, 4, 20, 9, 0, 0, TimeSpan.Zero) - DateTimeOffset.UtcNow };
            var availability = new Availability(s.GetRequiredService<INabdDb>(), s.GetRequiredService<ITenantContext>(), clock);
            return (await availability.SlotsAsync(doctor, new(2027, 4, 23), new(2027, 4, 30), default)).Select(x => x.StartsAt).ToArray();
        });
        DateTime Utc(int day, int hour, int minute) => new(2027, 4, day, hour, minute, 0, DateTimeKind.Utc);
        Assert.Equal([Utc(22, 22, 0), Utc(22, 22, 30), Utc(22, 23, 0), Utc(22, 23, 30), Utc(29, 22, 0), Utc(29, 22, 30)], starts);
    }
}
