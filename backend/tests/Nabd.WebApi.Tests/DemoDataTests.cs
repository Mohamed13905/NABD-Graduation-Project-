using System.Text.Json;

namespace Nabd.WebApi.Tests;

public class DemoDataTests(ApiFixture fixture) : IClassFixture<ApiFixture>
{
    private const string Password = "Demo-pass-2026";

    private async Task<ApiClient> SignInAsync(string email)
    {
        var client = fixture.Client("nabd");
        await client.LoginAsync(email, Password);
        return client;
    }

    private static string[] All(JsonElement list, string property) => [.. list.EnumerateArray().Select(x => x.GetProperty(property).ToString())];

    [Fact]
    public async Task Demo_data_fills_the_first_clinic_once()
    {
        var weak = await Assert.ThrowsAsync<InvalidOperationException>(() => DemoData.AddAsync(fixture.Services, "short", default));
        Assert.StartsWith("Set Demo:Password first.", weak.Message);

        Assert.True(await DemoData.AddAsync(fixture.Services, Password, default));
        Assert.False(await DemoData.AddAsync(fixture.Services, Password, default));

        // The patient has visits, a prescription, a conversation with the doctor, exercises and insurance.
        var patient = await SignInAsync(DemoData.PatientEmail);
        Assert.Equal(["confirmed", "confirmed"], All(await patient.GetAsync("/api/appointments/mine"), "status"));
        Assert.Equal(["Essential hypertension, controlled"], All(await patient.GetAsync("/api/prescriptions"), "diagnosis"));
        Assert.Equal(2, (await patient.GetAsync("/api/messages/threads")).GetArrayLength()); // one per doctor they visit
        Assert.Equal(2, (await patient.GetAsync("/api/physio/prescriptions")).GetArrayLength());
        Assert.Single((await patient.GetAsync("/api/physio/sessions")).EnumerateArray());
        Assert.Equal(80, (await patient.GetAsync("/api/profile")).GetProperty("insurance").GetProperty("coveragePercent").GetInt32());

        // Staff sign in with the same password and see their side.
        var doctor = await SignInAsync("sara@nabd.test");
        Assert.Equal(3, (await doctor.GetAsync($"/api/messages?patientId={(await patient.GetAsync("/api/me")).GetProperty("patientId")}")).GetArrayLength());
        var admin = await SignInAsync(DemoData.AdminEmail);
        Assert.Equal(5, (await admin.GetAsync("/api/admin/doctors")).GetArrayLength());
        Assert.Equal(2, (await fixture.Client("nabd").GetAsync("/api/articles")).GetArrayLength());

        // Every demo doctor can be booked in the coming days.
        foreach (var d in (await fixture.Client("nabd").GetAsync("/api/doctors")).EnumerateArray())
            Assert.NotEqual(0, (await fixture.Client("nabd").GetAsync($"/api/doctors/{d.GetProperty("id")}/dates")).GetArrayLength());
    }
}
