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

/// <summary>Shared steps. Each test class below has its own database, so the classes run at the same time.</summary>
public abstract class BookingSteps(ApiFixture fixture)
{
    private protected readonly ApiFixture api = fixture;
    private protected static readonly HttpMethod Get = HttpMethod.Get, Post = HttpMethod.Post;

    private protected sealed record Clinic(string Slug, Guid Id, ApiClient Admin, ApiClient Doctor, Guid DoctorId, Guid BranchId);

    /// <summary>A clinic where it is around noon now, so that "today" never ends in the middle of a test. The doctor works all day, every day.</summary>
    private protected async Task<Clinic> NewClinicAsync(decimal fee = 350)
    {
        var behind = DateTime.UtcNow.Hour - 12;
        var (slug, id, admin) = await api.NewClinicAsync(behind == 0 ? "Etc/GMT" : $"Etc/GMT{behind:+0;-0}");
        await admin.PostAsync("/api/admin/specialties", new
        {
            key = "cardiology",
            details = new { nameEn = "Cardiology", descriptionEn = "Heart", icon = "Heart", module = "none", isActive = true, isBookable = true, aiEnabled = true, qdrantCollectionName = $"c{Guid.NewGuid():N}" },
        });
        var branch = (await admin.PostAsync("/api/admin/branches", new { nameEn = "Main", addressEn = "St", phone = "+201111111111", isActive = true })).GetProperty("id").GetGuid();
        var (doctor, doctorId) = await NewDoctorAsync(slug, admin, "doctor@example.com", fee);
        for (var day = 0; day < 3; day++)
            await admin.PostAsync($"/api/admin/doctors/{doctorId}/schedules", new
            {
                branchId = branch, day = DateTime.UtcNow.AddHours(-behind).AddDays(day).DayOfWeek.ToString().ToLowerInvariant(), startTime = "00:00", endTime = "23:30", slotMinutes = 30,
            });
        return new(slug, id, admin, doctor, doctorId, branch);
    }

    private protected async Task<(ApiClient, Guid)> NewDoctorAsync(string slug, ApiClient admin, string email, decimal fee = 350)
    {
        var created = await admin.PostAsync("/api/admin/doctors", new
        {
            email, details = new { nameEn = "Dr Test", titleEn = "Consultant", bioEn = "Bio", years = 5, fee, specialtyKeys = new[] { "cardiology" }, isActive = true },
        });
        var client = api.Client(slug);
        await client.AcceptInvitationAsync(email);
        return (client, created.GetProperty("id").GetGuid());
    }

    private protected async Task<ApiClient> NewPatientAsync(Clinic clinic, string email)
    {
        var client = api.Client(clinic.Slug);
        await client.NewPatientAsync(email);
        await client.PutAsync("/api/profile", new { nameEn = "Mona Ali", dateOfBirth = "1990-05-01", phone = "+201000000001", allergies = Array.Empty<string>(), chronic = Array.Empty<string>() });
        return client;
    }

    /// <summary>Free times that have not started, soonest first.</summary>
    private protected async Task<string[]> FreeAsync(Clinic c)
    {
        var dates = await api.Client(c.Slug).GetAsync($"/api/doctors/{c.DoctorId}/dates");
        var slots = await api.Client(c.Slug).GetAsync($"/api/doctors/{c.DoctorId}/slots?date={dates[0].GetString()}&branchId={c.BranchId}");
        return [.. slots.EnumerateArray().Where(s => s.GetProperty("available").GetBoolean()).Select(s => s.GetProperty("startsAt").GetString()!)];
    }

    private protected static object Booking(Clinic c, string startsAt, Guid? conversationId = null) =>
        new { doctorId = c.DoctorId, specialtyKey = "cardiology", branchId = c.BranchId, startsAt, conversationId };

    private protected static async Task<Guid> HoldAsync(Clinic c, ApiClient patient, string startsAt, Guid? conversationId = null)
    {
        var held = await patient.PostAsync("/api/appointments/hold", Booking(c, startsAt, conversationId));
        Assert.Equal("held", held.GetProperty("status").GetString());
        return held.GetProperty("id").GetGuid();
    }

    private protected async Task<(Guid Payment, long Order)> CheckoutAsync(ApiClient patient, Guid appointment)
    {
        var checkout = await patient.PostAsync("/api/payments/checkout", new { appointmentId = appointment, method = "card" });
        return (checkout.GetProperty("paymentId").GetGuid(), api.Paymob.LastOrder);
    }

    private protected async Task<Guid> BookAsync(Clinic c, ApiClient patient, string startsAt)
    {
        var id = await HoldAsync(c, patient, startsAt);
        await PayAsync((await CheckoutAsync(patient, id)).Order);
        Assert.Equal("confirmed", await StatusAsync(patient, id));
        return id;
    }

    private protected async Task PayAsync(long order, Dictionary<string, object?>? changes = null) =>
        await api.Client(null).ExpectAsync(HttpStatusCode.NoContent, Post, api.Paymob.Callback(order, changes, out var body), body);

    private protected static async Task<string?> StatusAsync(ApiClient client, Guid id) => (await client.GetAsync($"/api/appointments/{id}")).GetProperty("status").GetString();

    private protected async Task<(HubConnection Hub, ConcurrentQueue<JsonElement> Received)> ListenAsync(ApiClient user, string hub, string message)
    {
        var received = new ConcurrentQueue<JsonElement>();
        var connection = new HubConnectionBuilder().WithUrl($"https://localhost/hubs/{hub}", o =>
        {
            o.HttpMessageHandlerFactory = _ => api.Server.CreateHandler();
            o.Transports = HttpTransportType.LongPolling;
            o.AccessTokenProvider = () => Task.FromResult(user.AccessToken);
        }).Build();
        connection.On<JsonElement>(message, received.Enqueue);
        await connection.StartAsync();
        return (connection, received);
    }

    private protected static async Task<JsonElement> NextAsync(ConcurrentQueue<JsonElement> received)
    {
        for (var i = 0; i < 100; i++)
        {
            if (received.TryDequeue(out var message)) return message;
            await Task.Delay(50);
        }

        throw new TimeoutException("No live update arrived.");
    }
}
