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

public class BookingTests(ApiFixture fixture) : BookingSteps(fixture), IClassFixture<ApiFixture>
{
    [Fact]
    public async Task Patient_books_pays_and_everyone_concerned_is_told()
    {
        var c = await NewClinicAsync();
        var (patient, other) = (await NewPatientAsync(c, "one@example.com"), await NewPatientAsync(c, "two@example.com"));
        var time = (await FreeAsync(c))[0];
        var id = await HoldAsync(c, patient, time);
        Assert.Equal(id, await HoldAsync(c, patient, time));
        Assert.DoesNotContain(time, await FreeAsync(c));
        await other.FailsAsync(HttpStatusCode.Conflict, "appointment.slot_taken", Post, "/api/appointments/hold", Booking(c, time));
        await other.FailsAsync(HttpStatusCode.NotFound, "appointment.not_found", Post, "/api/payments/checkout", new { appointmentId = id, method = "card" });

        Assert.Equal(["card"], (await patient.GetAsync("/api/payments/methods")).EnumerateArray().Select(m => m.GetString()));
        await patient.FailsAsync(HttpStatusCode.Conflict, "payment.method_unavailable", Post, "/api/payments/checkout", new { appointmentId = id, method = "kiosk" });
        var checkout = await patient.PostAsync("/api/payments/checkout", new { appointmentId = id, method = "card" });
        Assert.StartsWith("https://eg.checkout.paymob.com/?publicKey=egy_pk_test&clientSecret=", checkout.GetProperty("checkoutUrl").GetString());
        var sent = api.Paymob.LastRequest;
        Assert.Equal((35000, "EGP", FakePaymob.IntegrationId), (sent.GetProperty("amount").GetInt64(), sent.GetProperty("currency").GetString(), sent.GetProperty("payment_methods")[0].GetInt64()));
        Assert.InRange(sent.GetProperty("expiration").GetInt32(), 500, 600);
        Assert.DoesNotContain("cardio", sent.GetRawText(), StringComparison.OrdinalIgnoreCase);

        // Nothing but a correctly signed callback confirms the booking.
        var order = api.Paymob.LastOrder;
        var url = api.Paymob.Callback(order, null, out var body);
        var forged = api.Paymob.Callback(order, new() { ["success"] = false }, out _);
        foreach (var bad in new[] { "/api/payments/paymob/webhook", url[..^1] + (url[^1] == '0' ? '1' : '0'), forged })
            await api.Client(null).FailsAsync(HttpStatusCode.Unauthorized, "webhook.signature", Post, bad, body);
        await PayAsync(order, new() { ["success"] = false });
        await PayAsync(order, new() { ["success"] = false, ["pending"] = true });
        await PayAsync(order, new() { ["is_auth"] = true });
        await PayAsync(order, new() { ["amount_cents"] = 100 });
        await PayAsync(999_999_999);
        Assert.Equal("held", await StatusAsync(patient, id));

        var (patientHub, forPatient) = await ListenAsync(patient, "notifications", "AppointmentUpdated");
        var (doctorHub, forDoctor) = await ListenAsync(c.Doctor, "notifications", "AppointmentUpdated");
        var (otherHub, forOther) = await ListenAsync(other, "notifications", "AppointmentUpdated");
        var payment = checkout.GetProperty("paymentId").GetGuid();
        await PayAsync(order);
        foreach (var inbox in new[] { forPatient, forDoctor })
        {
            var update = await NextAsync(inbox);
            Assert.Equal((id, "confirmed"), (update.GetProperty("appointmentId").GetGuid(), update.GetProperty("status").GetString()));
        }

        // Paymob repeats callbacks, sometimes at the same moment. Only the first one counts.
        await Task.WhenAll(Enumerable.Range(0, 5).Select(_ => PayAsync(order)));
        Assert.Equal("paid", (await patient.GetAsync($"/api/payments/{payment}")).GetProperty("status").GetString());
        await other.FailsAsync(HttpStatusCode.NotFound, "payment.not_found", Get, $"/api/payments/{payment}");
        var notes = await patient.GetAsync("/api/notifications");
        Assert.Equal(1, notes.GetProperty("unread").GetInt32());
        var note = notes.GetProperty("items")[0].GetProperty("id").GetGuid();
        await other.FailsAsync(HttpStatusCode.NotFound, "notification.not_found", Post, $"/api/notifications/{note}/read");
        await patient.ExpectAsync(HttpStatusCode.NoContent, Post, $"/api/notifications/{note}/read");
        Assert.Equal(0, (await patient.GetAsync("/api/notifications")).GetProperty("unread").GetInt32());
        Assert.Equal(1, (await c.Doctor.GetAsync("/api/notifications")).GetProperty("unread").GetInt32());
        Assert.Equal(1, (await c.Doctor.GetAsync("/api/appointments")).GetArrayLength());
        Assert.Equal(1, (await patient.GetAsync("/api/appointments/mine")).GetArrayLength());
        Assert.Equal(0, (await other.GetAsync("/api/appointments/mine")).GetArrayLength());
        await patient.FailsAsync(HttpStatusCode.Conflict, "appointment.hold_expired", Post, "/api/payments/checkout", new { appointmentId = id, method = "card" });
        Assert.Empty(forOther);
        foreach (var hub in new[] { patientHub, doctorHub, otherHub }) await hub.DisposeAsync();
    }

    [Fact]
    public async Task Only_one_of_many_patients_gets_the_same_time()
    {
        var c = await NewClinicAsync();
        var patients = await Task.WhenAll(Enumerable.Range(0, 6).Select(i => NewPatientAsync(c, $"p{i}@example.com")));
        var free = await FreeAsync(c);
        var answers = await Task.WhenAll(patients.Select(async p =>
        {
            using var r = await p.SendAsync(Post, "/api/appointments/hold", Booking(c, free[0]));
            return r.StatusCode;
        }));
        Assert.Single(answers, HttpStatusCode.OK);
        Assert.Equal(5, answers.Count(a => a == HttpStatusCode.Conflict));

        // A patient holds one time at once, and cannot invent times.
        var winner = patients[Array.IndexOf(answers, HttpStatusCode.OK)];
        await HoldAsync(c, winner, free[1]);
        Assert.Contains(free[0], await FreeAsync(c));
        Assert.Equal(1, (await winner.GetAsync("/api/appointments/mine")).GetArrayLength());
        var odd = DateTime.Parse(free[0]).ToUniversalTime().AddMinutes(7).ToString("O");
        await winner.FailsAsync(HttpStatusCode.BadRequest, "appointment.slot_invalid", Post, "/api/appointments/hold", Booking(c, odd));
        var past = DateTime.Parse(free[0]).ToUniversalTime().AddDays(-7).ToString("O");
        await winner.FailsAsync(HttpStatusCode.BadRequest, "appointment.slot_invalid", Post, "/api/appointments/hold", Booking(c, past));
    }

    [Fact]
    public async Task Late_and_double_payments_are_never_lost()
    {
        var c = await NewClinicAsync();
        var (slow, late, twice) = (await NewPatientAsync(c, "slow@example.com"), await NewPatientAsync(c, "late@example.com"), await NewPatientAsync(c, "twice@example.com"));
        var free = await FreeAsync(c);
        var (slowId, lateId, twiceId) = (await HoldAsync(c, slow, free[0]), await HoldAsync(c, late, free[1]), await HoldAsync(c, twice, free[2]));
        var (slowPay, latePay) = (await CheckoutAsync(slow, slowId), await CheckoutAsync(late, lateId));
        var (first, second) = (await CheckoutAsync(twice, twiceId), await CheckoutAsync(twice, twiceId));

        await PayAsync(first.Order);
        await PayAsync(second.Order);
        Assert.Equal("confirmed", await StatusAsync(twice, twiceId));
        try
        {
            // Just after the hold ends, the time is still theirs.
            api.Clock.Offset = TimeSpan.FromMinutes(11);
            await PayAsync(slowPay.Order);
            Assert.Equal("confirmed", await StatusAsync(slow, slowId));

            api.Clock.Offset = TimeSpan.FromMinutes(13);
            await api.Services.GetRequiredService<HoldExpiry>().RunAsync(default);
            Assert.Equal("expired", await StatusAsync(late, lateId));
            await PayAsync(latePay.Order);
            Assert.Equal("expired", await StatusAsync(late, lateId));
        }
        finally
        {
            api.Clock.Offset = default;
        }

        var refunds = (await c.Admin.GetAsync("/api/admin/refunds")).EnumerateArray().Select(r => r.GetProperty("paymentId").GetGuid()).ToHashSet();
        Assert.Equal([second.Payment, latePay.Payment], refunds);

        // A refused refund changes nothing. A good one is recorded once, even when Paymob reports it as well.
        var refund = $"/api/admin/payments/{latePay.Payment}/refund";
        api.Paymob.RefuseRefunds = true;
        await c.Admin.FailsAsync(HttpStatusCode.ServiceUnavailable, "payment.refund_failed", Post, refund);
        api.Paymob.RefuseRefunds = false;
        await c.Admin.ExpectAsync(HttpStatusCode.NoContent, Post, refund);
        await PayAsync(latePay.Order, new() { ["id"] = 777_001, ["has_parent_transaction"] = true });
        await c.Admin.FailsAsync(HttpStatusCode.Conflict, "payment.refund_not_due", Post, refund);
        Assert.Equal("refunded", (await late.GetAsync($"/api/payments/{latePay.Payment}")).GetProperty("status").GetString());

        // A refund made in Paymob's own dashboard is recorded too. Part of the amount is not a full refund.
        await PayAsync(second.Order, new() { ["id"] = 777_002, ["has_parent_transaction"] = true, ["amount_cents"] = 5000 });
        Assert.Equal(1, (await c.Admin.GetAsync("/api/admin/refunds")).GetArrayLength());
        await PayAsync(second.Order, new() { ["id"] = 777_003, ["has_parent_transaction"] = true });
        Assert.Equal(0, (await c.Admin.GetAsync("/api/admin/refunds")).GetArrayLength());
        await c.Admin.FailsAsync(HttpStatusCode.Conflict, "payment.refund_not_due", Post, $"/api/admin/payments/{first.Payment}/refund");
    }

    [Fact]
    public async Task Bookings_can_be_moved_and_cancelled_only_by_the_people_concerned()
    {
        var c = await NewClinicAsync();
        var (patient, other) = (await NewPatientAsync(c, "one@example.com"), await NewPatientAsync(c, "two@example.com"));
        var (stranger, _) = await NewDoctorAsync(c.Slug, c.Admin, "colleague@example.com");
        var (_, _, otherClinic) = await api.NewClinicAsync();
        var free = await FreeAsync(c);
        var id = await BookAsync(c, patient, free[0]);
        var taken = await BookAsync(c, other, free[1]);

        object To(string time) => new { branchId = c.BranchId, startsAt = time };
        foreach (var outsider in new[] { other, stranger, otherClinic })
        {
            await outsider.FailsAsync(HttpStatusCode.NotFound, "appointment.not_found", Get, $"/api/appointments/{id}");
            await outsider.FailsAsync(HttpStatusCode.NotFound, "appointment.not_found", Post, $"/api/appointments/{id}/cancel", new { });
            await outsider.FailsAsync(HttpStatusCode.NotFound, "appointment.not_found", Post, $"/api/appointments/{id}/reschedule", To(free[3]));
        }

        await patient.FailsAsync(HttpStatusCode.Conflict, "appointment.slot_taken", Post, $"/api/appointments/{id}/reschedule", To(free[1]));
        var moved = await patient.PostAsync($"/api/appointments/{id}/reschedule", To(free[2]));
        Assert.Equal(free[2], moved.GetProperty("startsAt").GetString());
        var now = await FreeAsync(c);
        Assert.Contains(free[0], now);
        Assert.DoesNotContain(free[2], now);

        await patient.PostAsync($"/api/appointments/{id}/cancel", new { reason = "Travelling" });
        await patient.FailsAsync(HttpStatusCode.Conflict, "appointment.closed", Post, $"/api/appointments/{id}/cancel", new { });
        await c.Doctor.PostAsync($"/api/appointments/{taken}/cancel", new { });
        Assert.Equal(2, (await c.Admin.GetAsync("/api/admin/refunds")).GetArrayLength());
        var texts = (await other.GetAsync("/api/notifications")).GetProperty("items").EnumerateArray().Select(n => n.GetProperty("bodyEn").GetString()!).ToArray();
        Assert.Contains(texts, t => t.Contains("was cancelled") && t.Contains("refund"));
        Assert.Contains(free[2], await FreeAsync(c));
    }

    [Fact]
    public async Task Free_visits_need_no_payment_and_paid_ones_need_a_phone_number()
    {
        var c = await NewClinicAsync(fee: 0);
        var patient = api.Client(c.Slug);
        await patient.NewPatientAsync("one@example.com");
        var id = await HoldAsync(c, patient, (await FreeAsync(c))[0]);
        var checkout = await patient.PostAsync("/api/payments/checkout", new { appointmentId = id, method = "card" });
        Assert.Equal((JsonValueKind.Null, "confirmed"), (checkout.GetProperty("checkoutUrl").ValueKind, checkout.GetProperty("appointmentStatus").GetString()));

        var paid = await NewClinicAsync();
        var noPhone = api.Client(paid.Slug);
        await noPhone.NewPatientAsync("one@example.com");
        var held = await HoldAsync(paid, noPhone, (await FreeAsync(paid))[0]);
        await noPhone.FailsAsync(HttpStatusCode.Conflict, "patient.phone_required", Post, "/api/payments/checkout", new { appointmentId = held, method = "card" });
    }
}
