using System.Security.Claims;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Nabd.Application;
using Nabd.Application.Access;
using Nabd.Application.Appointments;
using Nabd.Application.Articles;
using Nabd.Application.Auth;
using Nabd.Application.Messages;
using Nabd.Application.Payments;
using Nabd.Application.Physiotherapy;
using Nabd.Application.Records;
using Nabd.Domain.Common;
using Nabd.Domain.Doctors;
using Nabd.Domain.Identity;
using Nabd.Domain.Patients;
using Nabd.Domain.Payments;
using Nabd.Domain.Records;
using Nabd.Infrastructure.Persistence;
using Nabd.Infrastructure.Security;

namespace Nabd.WebApi;

/// <summary>
/// Fills the first clinic with demo people and activity, so the app can be shown without typing data first.
/// Accounts use @nabd.test addresses, which receive no email, and share one password from Demo:Password.
/// Everything after the accounts goes through the app's own commands, acting as each person, so every rule still applies.
/// </summary>
public static class DemoData
{
    public const string PatientEmail = "patient@nabd.test", AdminEmail = "admin@nabd.test";

    private sealed record DemoDoctor(string Email, string NameEn, string NameAr, string Specialty, string TitleEn, string TitleAr, string BioEn, string BioAr, int Years, decimal Fee, string Branch);

    // Dr. Sara Nabil is free, so booking works before Paymob is set up.
    private static readonly DemoDoctor[] Doctors =
    [
        new("sara@nabd.test", "Dr. Sara Nabil", "د. سارة نبيل", "internal_medicine", "Consultant Internal Medicine", "استشاري الباطنة",
            "Mansoura University; diabetes and endocrinology fellowship.", "جامعة المنصورة؛ زمالة السكر والغدد الصماء.", 15, 0, "Maadi Branch"),
        new("hala@nabd.test", "Dr. Hala Mansour", "د. هالة منصور", "dermatology", "Consultant Dermatology", "استشاري الأمراض الجلدية",
            "Ain Shams University; fellowship in laser and cosmetic dermatology.", "جامعة عين شمس؛ زمالة الليزر والتجميل.", 10, 400, "Nasr City Branch"),
        new("youssef@nabd.test", "Dr. Youssef Fahmy", "د. يوسف فهمي", "ent", "Consultant ENT", "استشاري الأنف والأذن والحنجرة",
            "Alexandria University; fellowship in endoscopic sinus surgery.", "جامعة الإسكندرية؛ زمالة جراحات الجيوب الأنفية بالمنظار.", 12, 450, "Maadi Branch"),
        new("ahmed@nabd.test", "Dr. Ahmed Mahmoud", "د. أحمد محمود", "orthopedics", "Consultant Orthopedic Surgery", "استشاري جراحة العظام",
            "Cairo University; sports injury and joint replacement fellowship.", "جامعة القاهرة؛ زمالة إصابات الملاعب وتغيير المفاصل.", 12, 450, "Nasr City Branch"),
        new("mariam@nabd.test", "Dr. Mariam Adel", "د. مريم عادل", "physical_therapy", "Physical Therapy Specialist", "أخصائي العلاج الطبيعي",
            "Cairo University; sports rehabilitation specialist.", "جامعة القاهرة؛ أخصائية تأهيل إصابات الملاعب.", 8, 350, "Maadi Branch"),
    ];

    /// <summary>Saturday to Thursday. Friday is the weekend in Egypt.</summary>
    private static readonly DayOfWeek[] WorkDays = [DayOfWeek.Saturday, DayOfWeek.Sunday, DayOfWeek.Monday, DayOfWeek.Tuesday, DayOfWeek.Wednesday, DayOfWeek.Thursday];

    /// <summary>Returns false when the demo data is already there. Run seed first.</summary>
    public static async Task<bool> AddAsync(IServiceProvider root, string? password, CancellationToken ct)
    {
        // The same rule as signing up.
        var weak = new RegisterValidator(TimeProvider.System)
            .Validate(new RegisterCommand("Demo", null, PatientEmail, password ?? "", new(1990, 1, 1), Gender.Female))
            .Errors.FirstOrDefault(e => e.PropertyName == nameof(RegisterCommand.Password));
        if (weak is not null) throw new InvalidOperationException($"Set Demo:Password first. {weak.ErrorMessage}");

        Guid clinic;
        await using (var scope = root.CreateAsyncScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<NabdDbContext>();
            clinic = await db.Tenants.Where(t => t.Slug == FirstClinic.Slug).Select(t => (Guid?)t.Id).SingleOrDefaultAsync(ct)
                ?? throw new InvalidOperationException("Run seed first. It creates the clinic that the demo data goes into.");
        }

        var runner = root.GetRequiredService<TenantRunner>();
        var demo = new Demo(runner, clinic, ct);
        if (await runner.RunAsync(clinic, s => s.GetRequiredService<NabdDbContext>().Users.AnyAsync(u => u.Email == Email.Create(PatientEmail).Value, ct))) return false;

        var ids = await runner.RunAsync(clinic, s => CreateAccountsAsync(s, password!, ct));
        await demo.FillAsync(ids);
        return true;
    }

    private sealed record Accounts(Guid Admin, Guid Patient, Guid PatientId, Guid Second, Guid SecondId, Dictionary<string, (Guid User, Guid Doctor)> Doctors);

    /// <summary>Accounts are made directly: invitations and sign-up would send email codes to addresses that receive nothing.</summary>
    private static async Task<Accounts> CreateAccountsAsync(IServiceProvider services, string password, CancellationToken ct)
    {
        var db = services.GetRequiredService<NabdDbContext>();
        var hash = services.GetRequiredService<IPasswordService>().Hash(password);
        var today = DateOnly.FromDateTime(services.GetRequiredService<TimeProvider>().GetUtcNow().UtcDateTime);
        static LocalizedText T(string en, string ar) => LocalizedText.Create(en, ar).Value;

        User Account(string email, LocalizedText name, UserRole role)
        {
            var user = User.Register(Email.Create(email).Value, name, hash, role);
            user.ConfirmEmail();
            db.Users.Add(user);
            return user;
        }

        var admin = Account(AdminEmail, T("Clinic Admin", "إدارة العيادة"), UserRole.Admin);
        (Guid User, Guid Patient) NewPatient(string email, LocalizedText name, DateOnly born)
        {
            var user = Account(email, name, UserRole.Patient);
            var patient = Patient.Create(user.Id, name, born, Gender.Female, today).Value;
            db.Patients.Add(patient);
            return (user.Id, patient.Id);
        }

        var first = NewPatient(PatientEmail, T("Sara Atef", "ساره عاطف"), new(1996, 3, 13));
        var second = NewPatient("mona@nabd.test", T("Mona Samir", "منى سمير"), new(1984, 6, 3));

        var branches = await db.Branches.ToDictionaryAsync(b => b.Name.En, b => b.Id, ct);
        var specialties = await db.Specialties.ToDictionaryAsync(s => s.Key, ct);
        var doctors = new Dictionary<string, (Guid, Guid)>();
        foreach (var d in Doctors)
        {
            var user = Account(d.Email, T(d.NameEn, d.NameAr), UserRole.Doctor);
            var doctor = Doctor.Create(user.Id, T(d.NameEn, d.NameAr), T(d.TitleEn, d.TitleAr), T(d.BioEn, d.BioAr), d.Years, Money.Create(d.Fee).Value).Value;
            doctor.AssignSpecialty(specialties[d.Specialty]);
            foreach (var day in WorkDays) doctor.AddSchedule(branches[d.Branch], day, new(9, 0), new(21, 0), 30).OrThrow();
            db.Doctors.Add(doctor);
            doctors[d.Specialty] = (user.Id, doctor.Id);
        }

        await db.SaveChangesAsync(ct);
        return new(admin.Id, first.User, first.Patient, second.User, second.Patient, doctors);
    }

    private sealed class Demo(TenantRunner runner, Guid clinic, CancellationToken ct)
    {
        /// <summary>Times each patient is already booked at, because a patient cannot be in two visits at once.</summary>
        private readonly Dictionary<Guid, HashSet<DateTime>> _booked = [];

        public async Task FillAsync(Accounts a)
        {
            var (sara, hala, mariam) = (a.Doctors["internal_medicine"], a.Doctors["dermatology"], a.Doctors["physical_therapy"]);

            await AsAsync(a.Patient, UserRole.Patient, s => s.Send(new UpdateProfileCommand(
                "Sara Atef", "ساره عاطف", new(1996, 3, 13), "+201000000001", "Maadi", "O+", ["Penicillin"], ["Hypertension"]), ct));
            await AsAsync(a.Second, UserRole.Patient, s => s.Send(new UpdateProfileCommand(
                "Mona Samir", "منى سمير", new(1984, 6, 3), "+201000000002", "Nasr City", "A+", [], ["Type 2 diabetes"]), ct));
            await AsAsync(a.Admin, UserRole.Admin, s => s.Send(new SetInsuranceCommand(a.PatientId,
                new InsuranceDto("Misr Health Care", "مصر للرعاية الصحية", "MHC-204817", 80, new(2027, 12, 31))), ct));

            // Visits: a free one, which checkout confirms at once, and paid ones, confirmed here as if Paymob had answered.
            await BookAsync(a.Patient, sara.Doctor, "internal_medicine", paid: false);
            await BookAsync(a.Patient, mariam.Doctor, "physical_therapy", paid: true);
            await BookAsync(a.Second, hala.Doctor, "dermatology", paid: true);
            await BookAsync(a.Second, sara.Doctor, "internal_medicine", paid: false);

            await AsAsync(sara.User, UserRole.Doctor, s => s.Send(new IssuePrescriptionCommand(a.PatientId, "internal_medicine",
                "Essential hypertension, controlled", "Low-salt diet and a daily 30-minute walk. Measure blood pressure twice a week.",
                [new MedicationInput("Amlodipine", "5 mg", "Once a day", "30 days", "In the morning"), new MedicationInput("Vitamin D3", "1000 IU", "Once a day", "60 days", null)],
                [new OrderedTestInput("Lipid panel", OrderedTestKind.Lab), new OrderedTestInput("Kidney function tests", OrderedTestKind.Lab)]), ct));

            await AsAsync(a.Patient, UserRole.Patient, s => s.Send(new SendDirectMessageCommand(null, sara.Doctor, "صباح الخير يا دكتورة، آخد الأملوديبين قبل الفطار ولا بعده؟", null), ct));
            await AsAsync(sara.User, UserRole.Doctor, s => s.Send(new SendDirectMessageCommand(a.PatientId, null, "مفيش فرق، المهم تاخديه في نفس الميعاد كل يوم.", null), ct));
            await AsAsync(a.Patient, UserRole.Patient, s => s.Send(new SendDirectMessageCommand(null, sara.Doctor, "شكرًا يا دكتورة!", null), ct));

            await AsAsync(sara.User, UserRole.Doctor, s => s.Send(new SaveArticleCommand(null, "internal_medicine",
                "Living well with high blood pressure", "التعايش الصحي مع ارتفاع ضغط الدم",
                "Take your medicine at the same time every day, cut down on salt, and walk for 30 minutes most days. Measure your blood pressure at home and bring the readings to your visit.",
                "تناول دواءك في الموعد نفسه يوميًا، وقلّل الملح، وامشِ 30 دقيقة معظم أيام الأسبوع. قِس ضغطك في البيت واحضر القراءات معك في الزيارة.", null), ct));
            await AsAsync(sara.User, UserRole.Doctor, s => s.Send(new SaveArticleCommand(null, null,
                "Five habits for a healthy heart", "خمس عادات لقلب سليم",
                "Sleep seven to eight hours, eat vegetables every day, stay active, do not smoke, and have a check-up once a year.",
                "نم من سبع إلى ثماني ساعات، وتناول الخضروات يوميًا، وتحرّك باستمرار، ولا تدخّن، وأجرِ فحصًا دوريًا مرة كل عام.", null), ct));

            var exercise = await AsAsync(mariam.User, UserRole.Doctor, s => s.Send(new PrescribeExerciseCommand(a.PatientId, "knee_extension", 3, 10), ct));
            await AsAsync(mariam.User, UserRole.Doctor, s => s.Send(new PrescribeExerciseCommand(a.PatientId, "squat", 2, 8), ct));
            await AsAsync(a.Patient, UserRole.Patient, s => s.Send(new LogPhysioSessionCommand(exercise.Id, null, 3, 28, 2, null), ct));
        }

        private async Task BookAsync(Guid patient, Guid doctor, string specialty, bool paid)
        {
            var slot = await AsAsync<SlotDto>(patient, UserRole.Patient, async s =>
            {
                var dates = await s.Send(new ListDatesQuery(doctor, null), ct);
                if (dates.IsFailure) return dates.Error;
                foreach (var date in dates.Value)
                {
                    var slots = await s.Send(new ListSlotsQuery(doctor, null, date), ct);
                    if (slots.IsFailure) return slots.Error;
                    // The earliest free time: today while the clinic is open, so check-in and the live queue can be shown.
                    var taken = _booked.GetValueOrDefault(patient) ?? [];
                    if (slots.Value.Where(x => x.Available && !taken.Contains(x.StartsAt)).FirstOrDefault() is { } free) return free;
                }

                return Error.Conflict("demo.no_slot", "The doctor has no free time.");
            });
            (_booked.TryGetValue(patient, out var times) ? times : _booked[patient] = []).Add(slot.StartsAt);
            var held = await AsAsync(patient, UserRole.Patient, s => s.Send(new HoldAppointmentCommand(doctor, specialty, slot.BranchId, slot.StartsAt, null), ct));
            if (!paid)
            {
                await AsAsync(patient, UserRole.Patient, s => s.Send(new CheckoutCommand(held.Id, PaymentMethod.Card), ct));
                return;
            }

            await runner.RunAsync(clinic, async services =>
            {
                var db = services.GetRequiredService<NabdDbContext>();
                var appointment = await db.Appointments.SingleAsync(x => x.Id == held.Id, ct);
                appointment.Confirm(services.GetRequiredService<TimeProvider>().GetUtcNow().UtcDateTime).OrThrow();
                await db.SaveChangesAsync(ct);
                return true;
            });
        }

        /// <summary>Runs one request as this person, as if they had signed in.</summary>
        private Task<T> AsAsync<T>(Guid userId, UserRole role, Func<ISender, Task<Result<T>>> work) => runner.RunAsync(clinic, async services =>
        {
            var accessor = services.GetRequiredService<IHttpContextAccessor>();
            var identity = new ClaimsIdentity([new(NabdClaims.UserId, userId.ToString()), new(NabdClaims.Role, role.ToString())], "demo");
            accessor.HttpContext = new DefaultHttpContext { RequestServices = services, User = new ClaimsPrincipal(identity) };
            try
            {
                var result = await work(services.GetRequiredService<ISender>());
                return result.IsFailure ? throw new InvalidOperationException($"Demo data stopped: {result.Error.Code}. {result.Error.Message}") : result.Value;
            }
            finally
            {
                accessor.HttpContext = null;
            }
        });
    }

    private static void OrThrow(this Result result)
    {
        if (result.IsFailure) throw new InvalidOperationException($"Demo data stopped: {result.Error.Code}. {result.Error.Message}");
    }
}
