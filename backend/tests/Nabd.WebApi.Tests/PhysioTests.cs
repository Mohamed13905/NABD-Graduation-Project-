using System.Net;
using System.Text.Json;

namespace Nabd.WebApi.Tests;

public class PhysioTests(ApiFixture fixture) : BookingSteps(fixture), IClassFixture<ApiFixture>
{
    /// <summary>A clinic whose doctor also practises physical therapy.</summary>
    private async Task<Clinic> PhysioClinicAsync()
    {
        var c = await NewClinicAsync();
        await c.Admin.PostAsync("/api/admin/specialties", new
        {
            key = "physical_therapy", details = new { nameEn = "Physical Therapy", descriptionEn = "Exercises", icon = "Dumbbell", module = "physical_therapy", isActive = true, isBookable = true },
        });
        await c.Admin.PutAsync($"/api/admin/doctors/{c.DoctorId}", new
        {
            nameEn = "Dr Test", titleEn = "Consultant", bioEn = "Bio", years = 5, fee = 350, specialtyKeys = new[] { "cardiology", "physical_therapy" }, isActive = true,
        });
        return c;
    }

    private async Task BookPhysioAsync(Clinic c, ApiClient patient)
    {
        var held = await patient.PostAsync("/api/appointments/hold", new { doctorId = c.DoctorId, specialtyKey = "physical_therapy", branchId = c.BranchId, startsAt = (await FreeAsync(c))[0] });
        await PayAsync((await CheckoutAsync(patient, held.GetProperty("id").GetGuid())).Order);
    }

    private static object Exercise(Guid patientId, string key = "squat", int sets = 3, int reps = 10) => new { patientId, exerciseKey = key, sets, reps };

    private static object Manual(Guid prescriptionId, int pain = 2) => new { prescriptionId, setsDone = 3, repsDone = 30, painLevel = pain };

    [Fact]
    public async Task Therapist_assigns_an_exercise_the_patient_logs_it_and_the_therapist_confirms_it()
    {
        var c = await PhysioClinicAsync();
        var patient = await NewPatientAsync(c, "one@example.com");
        var patientId = (await patient.GetAsync("/api/me")).GetProperty("patientId").GetGuid();

        // Nothing opens before a physical therapy visit is paid for.
        await patient.FailsAsync(HttpStatusCode.Forbidden, "physio.no_booking", Get, "/api/physio/prescriptions");
        await c.Doctor.FailsAsync(HttpStatusCode.NotFound, "patient.not_found", Post, "/api/physio/prescriptions", Exercise(patientId));
        await BookPhysioAsync(c, patient);
        Assert.True((await patient.GetAsync("/api/me")).GetProperty("canUsePhysicalTherapy").GetBoolean());

        var exercises = await patient.GetAsync("/api/physio/exercises");
        Assert.Equal(["knee_extension", "neck_tilt", "shoulder_raise", "squat"], exercises.EnumerateArray().Select(e => e.GetProperty("key").GetString()).Order());
        await c.Doctor.FailsAsync(HttpStatusCode.BadRequest, "exercise.amount", Post, "/api/physio/prescriptions", Exercise(patientId, sets: 0));
        await c.Doctor.FailsAsync(HttpStatusCode.NotFound, "exercise.not_found", Post, "/api/physio/prescriptions", Exercise(patientId, "cartwheel"));

        // Prescribing the same exercise again replaces it.
        await c.Doctor.PostAsync("/api/physio/prescriptions", Exercise(patientId));
        var squat = await c.Doctor.PostAsync("/api/physio/prescriptions", Exercise(patientId, sets: 4, reps: 12));
        var mine = await patient.GetAsync("/api/physio/prescriptions");
        Assert.Equal((1, 4, 12), (mine.GetArrayLength(), mine[0].GetProperty("sets").GetInt32(), mine[0].GetProperty("reps").GetInt32()));
        Assert.Equal("physio_updated", (await patient.GetAsync("/api/notifications")).GetProperty("items")[0].GetProperty("kind").GetString());

        var prescriptionId = squat.GetProperty("id").GetGuid();
        await patient.FailsAsync(HttpStatusCode.BadRequest, "physio.pain", Post, "/api/physio/sessions", Manual(prescriptionId, pain: 11));
        await patient.FailsAsync(HttpStatusCode.BadRequest, "physio.manual", Post, "/api/physio/sessions", new
        {
            prescriptionId, setsDone = 1, repsDone = 1, painLevel = 0, measurements = new[] { new { repNumber = 1, joint = "right_knee", angle = 90.0, isCorrect = true } },
        });
        var manual = await patient.PostAsync("/api/physio/sessions", Manual(prescriptionId));
        Assert.Equal(JsonValueKind.Null, manual.GetProperty("formScore").ValueKind);

        // A tracked session keeps the angles, and one of its two reps was wrong.
        var tracked = await patient.PostAsync("/api/physio/sessions", new
        {
            prescriptionId, engine = "media_pipe_pose", setsDone = 1, repsDone = 2, painLevel = 1,
            measurements = new[]
            {
                new { repNumber = 1, joint = "right_knee", angle = 95.5, isCorrect = true, feedback = (string?)null },
                new { repNumber = 2, joint = "right_knee", angle = 150.0, isCorrect = false, feedback = (string?)"Bend lower" },
            },
        });
        Assert.Equal((50, 2, "squat"), (tracked.GetProperty("formScore").GetInt32(), tracked.GetProperty("measurementCount").GetInt32(), tracked.GetProperty("exerciseKey").GetString()));

        Assert.Equal(2, (await c.Doctor.GetAsync($"/api/physio/sessions?patientId={patientId}")).GetArrayLength());
        var id = manual.GetProperty("id").GetGuid();
        var confirmed = await c.Doctor.PostAsync($"/api/physio/sessions/{id}/confirm", new { comment = "Good progress" });
        Assert.Equal(JsonValueKind.String, confirmed.GetProperty("confirmedAt").ValueKind);
        await c.Doctor.FailsAsync(HttpStatusCode.Conflict, "physio.confirmed", Post, $"/api/physio/sessions/{id}/confirm", new { comment = "Again" });

        var seen = (await patient.GetAsync("/api/physio/sessions")).EnumerateArray().Single(s => s.GetProperty("id").GetGuid() == id);
        Assert.Equal("Good progress", seen.GetProperty("doctorComment").GetString());
    }

    [Fact]
    public async Task Others_cannot_see_or_use_someone_elses_exercises()
    {
        var c = await PhysioClinicAsync();
        var (one, two) = (await NewPatientAsync(c, "one@example.com"), await NewPatientAsync(c, "two@example.com"));
        var oneId = (await one.GetAsync("/api/me")).GetProperty("patientId").GetGuid();
        await BookPhysioAsync(c, one);
        await BookPhysioAsync(c, two);
        var squat = (await c.Doctor.PostAsync("/api/physio/prescriptions", Exercise(oneId))).GetProperty("id").GetGuid();
        await one.PostAsync("/api/physio/sessions", Manual(squat));

        Assert.Equal(0, (await two.GetAsync("/api/physio/prescriptions")).GetArrayLength());
        Assert.Equal(0, (await two.GetAsync("/api/physio/sessions")).GetArrayLength());
        await two.FailsAsync(HttpStatusCode.NotFound, "physio.prescription_not_found", Post, "/api/physio/sessions", Manual(squat));

        // A doctor without physical therapy gets nothing, even for a patient they may otherwise open.
        var (cardio, _) = await NewDoctorAsync(c.Slug, c.Admin, "heart@example.com");
        await cardio.FailsAsync(HttpStatusCode.Forbidden, "physio.not_therapist", Get, "/api/physio/sessions");
        await cardio.FailsAsync(HttpStatusCode.Forbidden, "physio.not_therapist", Post, "/api/physio/prescriptions", Exercise(oneId));

        // A therapist cannot prescribe to a patient whose only visit was not physical therapy.
        var three = await NewPatientAsync(c, "three@example.com");
        await BookAsync(c, three, (await FreeAsync(c))[0]);
        var threeId = (await three.GetAsync("/api/me")).GetProperty("patientId").GetGuid();
        await c.Doctor.FailsAsync(HttpStatusCode.Conflict, "physio.patient_not_booked", Post, "/api/physio/prescriptions", Exercise(threeId));
    }
}
