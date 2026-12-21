using System.Net;

namespace Nabd.WebApi.Tests;

public class StatsTests(ApiFixture fixture) : BookingSteps(fixture), IClassFixture<ApiFixture>
{
    [Fact]
    public async Task Admins_see_paid_visits_per_day()
    {
        var c = await NewClinicAsync(fee: 350);
        var patient = await NewPatientAsync(c, "stats@example.com");
        var free = await FreeAsync(c);
        await BookAsync(c, patient, free[0]);
        await HoldAsync(c, patient, free[1]);

        var (from, to) = (DateOnly.FromDateTime(DateTime.UtcNow.AddDays(-2)), DateOnly.FromDateTime(DateTime.UtcNow.AddDays(3)));
        var days = (await c.Admin.GetAsync($"/api/admin/stats?from={from:yyyy-MM-dd}&to={to:yyyy-MM-dd}")).EnumerateArray().ToArray();

        // Every day is listed, and the hold that was never paid does not count.
        Assert.Equal(6, days.Length);
        Assert.Equal((1, 350m), (days.Sum(d => d.GetProperty("total").GetInt32()), days.Sum(d => d.GetProperty("revenue").GetDecimal())));
        await c.Admin.FailsAsync(HttpStatusCode.BadRequest, "stats.range", Get, $"/api/admin/stats?from={to:yyyy-MM-dd}&to={from:yyyy-MM-dd}");
        await c.Doctor.ExpectAsync(HttpStatusCode.Forbidden, Get, $"/api/admin/stats?from={from:yyyy-MM-dd}&to={to:yyyy-MM-dd}");
    }
}
