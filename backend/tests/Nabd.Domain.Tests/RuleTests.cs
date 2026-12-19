using Nabd.Domain.Appointments;
using Nabd.Domain.Catalogue;
using Nabd.Domain.Common;
using Nabd.Domain.Identity;
using Nabd.Domain.Patients;
using Nabd.Domain.Payments;
using Nabd.Domain.Physiotherapy;
using Nabd.Domain.Records;
using Nabd.Domain.Tenants;
using static Nabd.Domain.Tests.Samples;

namespace Nabd.Domain.Tests;

public class RuleTests
{
    private readonly Specialty _specialty = Specialty();

    [Theory]
    [InlineData("a@b.co", true)]
    [InlineData(" Name@Clinic.Example ", true)]
    [InlineData("a@b", false)]
    [InlineData("a b@c.co", false)]
    [InlineData(null, false)]
    public void Email_is_checked(string? value, bool valid) => Assert.Equal(valid, Email.Create(value).IsSuccess);

    [Theory]
    [InlineData("+20 100 000 0000", true)]
    [InlineData("19999", false)]
    [InlineData("+20abc0000000", false)]
    public void Phone_is_checked(string value, bool valid) => Assert.Equal(valid, PhoneNumber.Create(value).IsSuccess);

    [Fact]
    public void Money_converts_to_minor_units()
    {
        Assert.Equal(35050, Money.Create(350.50m).Value.MinorUnits);
        Assert.True(Money.Create(1.005m).IsFailure);
        Assert.True(Money.Create(-1).IsFailure);
    }

    [Fact]
    public void Branding_and_ai_settings_are_checked()
    {
        Fails(Branding.Create(null, "red", "#FFFFFF", ThemeMode.Light, Language.Ar), "branding.color");
        Fails(Branding.Create("javascript:alert(1)", "#000000", "#FFFFFF", ThemeMode.Light, Language.Ar), "branding.logo");
        Fails(_specialty.ConfigureAi(true, null, null), "specialty.collection_required");
        Fails(Catalogue.Specialty.Create("Not Valid", Text("x"), Text("x"), "Heart"), "specialty.key");
    }

    [Fact]
    public void Otp_expires_locks_after_five_guesses_and_works_once()
    {
        OtpCode Issue() => OtpCode.Issue(Guid.NewGuid(), OtpPurpose.EmailConfirmation, "hash", Now);
        static bool Right(string h) => h == "hash";
        static bool Wrong(string h) => false;

        var used = Issue();
        Assert.True(used.Verify(Right, Now.AddMinutes(9)).IsSuccess);
        Fails(used.Verify(Right, Now), "otp.invalid");
        Fails(Issue().Verify(Right, Now.AddMinutes(10)), "otp.invalid");

        var guessed = Issue();
        for (var i = 0; i < OtpCode.MaxAttempts; i++) Fails(guessed.Verify(Wrong, Now), "otp.invalid");
        Fails(guessed.Verify(Right, Now), "otp.invalid");

        Assert.False(guessed.TryRenew("new", Now.AddSeconds(59)));
        Assert.True(guessed.TryRenew("hash", Now.AddSeconds(60)));
        Assert.True(guessed.Verify(Right, Now.AddSeconds(61)).IsSuccess);
        Assert.False(guessed.TryRenew("hash", Now.AddMinutes(5)));
    }

    [Fact]
    public void Login_locks_after_five_failures()
    {
        var user = User.Register(Email.Create("p@example.com").Value, Text("P"), "hash", UserRole.Patient);
        Fails(user.CanSignIn(Now), "user.email_unconfirmed");
        user.ConfirmEmail();
        for (var i = 0; i < User.MaxFailedLogins; i++) user.RecordFailedLogin(Now);
        Fails(user.CanSignIn(Now), "user.locked");
        Assert.True(user.CanSignIn(Now + User.LockoutTime).IsSuccess);
        var stamp = user.SecurityStamp;
        user.ChangePassword("new");
        Assert.NotEqual(stamp, user.SecurityStamp);
    }

    [Fact]
    public void Refresh_token_works_once()
    {
        var token = RefreshToken.Issue(User.Register(Email.Create("p@example.com").Value, Text("P"), "hash", UserRole.Patient), "a", Now.AddDays(7));
        var next = token.Rotate("b", Now.AddDays(7), Now).Value;
        Assert.Equal(token.FamilyId, next.FamilyId);
        Assert.Equal(next.Id, token.ReplacedById);
        Fails(token.Rotate("c", Now.AddDays(7), Now), "token.invalid");
    }

    [Fact]
    public void Schedule_gives_whole_slots_and_refuses_overlaps()
    {
        var doctor = Doctor(_specialty);
        var shift = doctor.AddSchedule(Guid.NewGuid(), DayOfWeek.Sunday, new(9, 0), new(10, 45), 30).Value;
        Assert.Equal([new(9, 0), new(9, 30), new(10, 0)], shift.SlotStarts());
        Fails(doctor.AddSchedule(Guid.NewGuid(), DayOfWeek.Sunday, new(10, 0), new(12, 0), 30), "schedule.overlap");
        Assert.True(doctor.AddSchedule(Guid.NewGuid(), DayOfWeek.Sunday, new(10, 45), new(12, 0), 30).IsSuccess);
        // The last slot of a shift that ends just before midnight must not wrap to the next day.
        Assert.Single(doctor.AddSchedule(Guid.NewGuid(), DayOfWeek.Monday, new(23, 0), new(23, 59), 30).Value.SlotStarts());
    }

    [Fact]
    public void Appointment_is_confirmed_only_while_the_hold_is_valid()
    {
        var doctor = Doctor(_specialty);
        Fails(Appointment.Hold(Guid.NewGuid(), doctor, Guid.NewGuid(), Guid.NewGuid(), Now.AddHours(1), 30, null, Now), "appointment.specialty");
        Fails(Appointment.Hold(Guid.NewGuid(), doctor, _specialty.Id, Guid.NewGuid(), Now, 30, null, Now), "appointment.past");

        // A payment may arrive a moment late, but not after the time was given up.
        Assert.True(Hold(doctor, _specialty.Id).Confirm(Now.AddMinutes(11)).IsSuccess);
        var expired = Hold(doctor, _specialty.Id);
        Assert.True(expired.Expire(Now.AddMinutes(10)).IsSuccess);
        Fails(expired.Confirm(Now.AddMinutes(11)), "appointment.hold_expired");
        var a = Hold(doctor, _specialty.Id);
        Fails(a.Expire(Now.AddMinutes(9)), "appointment.not_expired");
        Fails(a.Complete(), "appointment.not_confirmed");
        Assert.True(a.Confirm(Now).IsSuccess);
        Assert.True(a.Confirm(Now.AddHours(5)).IsSuccess);
        Fails(a.MarkNoShow(Now), "appointment.not_started");
        Assert.True(a.Reschedule(a.BranchId, Now.AddHours(3), 30, Now).IsSuccess);
        Fails(a.Cancel(null, Now.AddHours(3)), "appointment.closed");
        Assert.True(a.Complete().IsSuccess);
        Fails(a.Cancel(null, Now), "appointment.closed");
    }

    [Fact]
    public void Queue_moves_in_order()
    {
        var a = Hold(Doctor(_specialty), _specialty.Id);
        Fails(QueueTicket.Issue(a, new(2027, 1, 10), 1), "queue.not_confirmed");
        a.Confirm(Now);
        var t = QueueTicket.Issue(a, new(2027, 1, 10), 1).Value;
        Fails(t.Finish(Now), "queue.invalid_step");
        Assert.True(t.Skip().IsSuccess);
        Assert.True(t.Call(Now).IsSuccess);
        Assert.True(t.Finish(Now).IsSuccess);
        Fails(t.Call(Now), "queue.invalid_step");
    }

    [Fact]
    public void Payment_needs_the_exact_amount_and_ignores_repeats()
    {
        var p = Payment.Start(Hold(Doctor(_specialty), _specialty.Id), PaymentMethod.Card, Now).Value;
        Fails(p.MarkPaid("t1", 100, "EGP", Now), "payment.amount_mismatch");
        Fails(p.MarkPaid("t1", 35000, "USD", Now), "payment.amount_mismatch");
        Assert.True(p.MarkFailed("t1", "declined").IsSuccess);
        Assert.True(p.MarkPaid("t2", 35000, "EGP", Now).IsSuccess);
        Assert.True(p.MarkPaid("t2", 35000, "EGP", Now).IsSuccess);
        Assert.Single(p.DomainEvents.OfType<PaymentSucceeded>());
        Fails(p.MarkPaid("t3", 35000, "EGP", Now), "payment.already_settled");
        Fails(p.MarkFailed("t1", "late"), "payment.already_settled");
        Assert.True(p.FlagForRefund().IsSuccess);
        Assert.True(p.MarkRefunded(Now).IsSuccess);
        Assert.False(p.NeedsRefund);
    }

    [Fact]
    public void Prescription_changes_create_a_new_version()
    {
        var doctor = Doctor(_specialty);
        MedicationInput[] meds = [new("Paracetamol", "500 mg", "Twice daily", "3 days", null)];
        Fails(Prescription.Issue(Guid.NewGuid(), doctor, _specialty.Id, null, "Flu", null, [], [], Now), "prescription.empty");
        var v1 = Prescription.Issue(Guid.NewGuid(), doctor, _specialty.Id, null, "Flu", null, meds, [], Now).Value;

        Fails(v1.Revise(Doctor(_specialty), "why", "Flu", null, meds, [], Now), "prescription.not_author");
        Fails(v1.Revise(doctor, "why", "", null, meds, [], Now), "prescription.diagnosis");
        Assert.Equal(PrescriptionStatus.Active, v1.Status);

        var v2 = v1.Revise(doctor, "Dose", "Flu", null, meds, [new("CBC", OrderedTestKind.Lab)], Now).Value;
        Assert.Equal((v1.SeriesId, 2, PrescriptionStatus.Superseded), (v2.SeriesId, v2.Version, v1.Status));
        Fails(v1.Cancel(doctor, "x"), "prescription.not_active");
    }

    [Fact]
    public void File_names_types_and_sizes_are_checked()
    {
        MedicalFile Make(string name) => MedicalFile.Create(Guid.NewGuid(), Guid.NewGuid(), _specialty.Id, MedicalFileKind.Lab, name, "application/pdf", 10, null).Value;
        Assert.Equal("a.pdf", Make("..\\..\\a.pdf").FileName);
        Assert.EndsWith(".pdf", Make(new string('x', 500) + ".pdf").FileName);
        Fails(MedicalFile.Create(Guid.NewGuid(), Guid.NewGuid(), null, MedicalFileKind.Lab, "a.html", "text/html", 10, null), "file.type");
        Fails(MedicalFile.Create(Guid.NewGuid(), Guid.NewGuid(), null, MedicalFileKind.Lab, "a.pdf", "application/pdf", MedicalFile.MaxBytes + 1, null), "file.size");
        Fails(Make("a.pdf").Review(Doctor(Specialty("ent")), "Fine", Now), "doctor.wrong_specialty");
    }

    [Fact]
    public void Physiotherapy_is_for_its_own_doctors_and_scores_tracked_reps()
    {
        var physio = Specialty("physical_therapy", module: SpecialtyModule.PhysicalTherapy);
        var therapist = Doctor(physio);
        var exercise = Exercise.Create("squat", Text("Squat"), Text("Bend")).Value;
        Fails(ExercisePrescription.Create(Guid.NewGuid(), Doctor(_specialty), _specialty, exercise, 3, 10), "physio.not_therapist");
        Fails(ExercisePrescription.Create(Guid.NewGuid(), Doctor(_specialty), physio, exercise, 3, 10), "physio.not_therapist");
        var order = ExercisePrescription.Create(Guid.NewGuid(), therapist, physio, exercise, 3, 10).Value;

        RepMeasurementInput[] reps = [new(1, "left_knee", 90, true, null), new(1, "right_knee", 60, false, "Bend more"), new(2, "left_knee", 92, true, null)];
        var session = PhysioSession.Log(order, TrackingEngine.MediaPipePose, 1, 2, 3, reps, Now).Value;
        Assert.Equal(50, session.FormScore);
        Fails(PhysioSession.Log(order, TrackingEngine.Manual, 1, 2, 3, reps, Now), "physio.manual");
        Fails(PhysioSession.Log(order, TrackingEngine.MoveNet, 1, 2, 3, [new(1, "left_knee", double.NaN, true, null)], Now), "physio.measurements");
        Fails(session.Confirm(Doctor(_specialty), null, Now), "physio.not_therapist");
        Assert.True(session.Confirm(therapist, null, Now).IsSuccess);
        Fails(session.Confirm(therapist, null, Now), "physio.confirmed");
    }

    [Fact]
    public void Patient_profile_is_checked()
    {
        var today = new DateOnly(2027, 1, 10);
        Fails(Patient.Create(Guid.NewGuid(), Text("P"), today.AddDays(1), Gender.Female, today), "patient.birth_date");
        var p = Patient.Create(Guid.NewGuid(), Text("P"), new(1990, 1, 1), Gender.Female, today).Value;
        Fails(p.UpdateProfile(Text("P"), new(1990, 1, 1), null, null, "Z+", today), "patient.blood_type");
        Assert.True(p.AddCondition(ConditionKind.Allergy, "Penicillin", null).IsSuccess);
        Fails(p.AddCondition(ConditionKind.Allergy, "penicillin", null), "condition.duplicate");
    }
}
