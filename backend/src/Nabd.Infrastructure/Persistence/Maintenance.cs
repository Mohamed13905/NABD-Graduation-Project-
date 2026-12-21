using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using Nabd.Application;
using Nabd.Application.Clinics;
using Nabd.Domain.Catalogue;
using Nabd.Domain.Common;
using Nabd.Domain.Identity;
using Nabd.Domain.Physiotherapy;
using Nabd.Domain.Tenants;

namespace Nabd.Infrastructure.Persistence;

/// <summary>Deletes codes and sign-in tokens a day after they expire, for all clinics. They hold no medical data.</summary>
public sealed class ExpiredSignInCleanup(IServiceScopeFactory scopes, TimeProvider clock, ILogger<ExpiredSignInCleanup> logger) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(TimeSpan.FromHours(6), clock);
        do
        {
            try
            {
                await using var scope = scopes.CreateAsyncScope();
                await RunAsync(scope.ServiceProvider.GetRequiredService<NabdDbContext>(), clock.GetUtcNow().UtcDateTime, stoppingToken);
            }
            catch (Exception e) when (e is not OperationCanceledException)
            {
                logger.LogError(e, "Cleaning up expired sign-in data failed. It runs again in six hours.");
            }
        }
        while (await timer.WaitForNextTickAsync(stoppingToken));
    }

    public static async Task RunAsync(NabdDbContext db, DateTime now, CancellationToken ct)
    {
        var before = now.AddDays(-1);
        await db.OtpCodes.IgnoreQueryFilters().Where(o => o.ExpiresAt < before).ExecuteDeleteAsync(ct);
        await db.RefreshTokens.IgnoreQueryFilters().Where(t => t.ExpiresAt < before).ExecuteDeleteAsync(ct);
    }
}

/// <summary>Creates the first clinic, its specialties, branches and exercises, and a platform admin. Running it again only adds missing exercises.</summary>
public static class FirstClinic
{
    public const string Slug = "nabd";

    public static async Task<bool> CreateAsync(IServiceProvider root, Email admin, CancellationToken ct)
    {
        await using (var scope = root.CreateAsyncScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<NabdDbContext>();
            await db.Database.MigrateAsync(ct);
            if (await db.Tenants.AnyAsync(t => t.Slug == Slug, ct)) return false;
        }

        static LocalizedText T(string en, string ar) => LocalizedText.Create(en, ar).Value;
        var clinic = Tenant.Create(Slug, T("NABD Clinic", "عيادة نبض"), admin, PhoneNumber.Create("+20 2 5550 0000").Value).Value;
        return await root.GetRequiredService<TenantRunner>().RunAsync(clinic.Id, async services =>
        {
            var db = services.GetRequiredService<NabdDbContext>();
            db.Add(clinic);
            services.GetRequiredService<StaffInvitations>().Add(admin, T("Platform Admin", "مدير المنصة"), UserRole.PlatformAdmin);

            Specialty Add(string key, string en, string ar, string icon, string aboutEn, string aboutAr, SpecialtyModule module = SpecialtyModule.None)
            {
                var s = Specialty.Create(key, T(en, ar), T(aboutEn, aboutAr), icon, module).Value;
                db.Add(s);
                return s;
            }

            Specialty[] withAi =
            [
                Add("dermatology", "Dermatology", "الجلدية", "Sparkles", "Skin, hair and laser care by consultants.", "العناية بالجلد والشعر والليزر على يد استشاريين."),
                Add("internal_medicine", "Internal Medicine", "الباطنة", "Stethoscope", "Comprehensive adult care and preventive checks.", "رعاية شاملة للبالغين وفحوصات وقائية."),
                Add("orthopedics", "Orthopedics", "العظام", "Bone", "Joints, spine and sports injuries.", "المفاصل والعمود الفقري وإصابات الملاعب."),
                Add("ent", "ENT", "الأنف والأذن والحنجرة", "Ear", "Ear, nose and throat care, including sinus conditions.", "رعاية الأنف والأذن والحنجرة بما فيها الجيوب الأنفية."),
                Add("physical_therapy", "Physical Therapy", "العلاج الطبيعي", "Dumbbell", "Book a physical therapist and follow your prescribed exercises.", "احجز أخصائي علاج طبيعي وتابع تمارينك الموصوفة.", SpecialtyModule.PhysicalTherapy),
            ];
            foreach (var s in withAi)
                if (s.ConfigureAi(true, $"nabd_{s.Key}", null) is { IsFailure: true } failed) throw new InvalidOperationException(failed.Error.Message);

            var labs = Add("radiology_labs", "Radiology & Labs", "الأشعة والتحاليل", "ScanLine", "Upload an X-ray, MRI or lab image for doctor review.", "ارفع صورة أشعة أو رنين أو تحليل ليراجعها الطبيب.");
            labs.Update(labs.Name, labs.Description, labs.Icon, isBookable: false, labs.Module);

            (string En, string Ar, string AddressEn, string AddressAr, string Phone)[] branches =
            [
                ("Maadi Branch", "فرع المعادي", "12 Road 9, Maadi, Cairo", "12 شارع 9، المعادي، القاهرة", "+20 2 5550 0001"),
                ("Nasr City Branch", "فرع مدينة نصر", "45 Abbas El-Akkad, Nasr City", "45 عباس العقاد، مدينة نصر", "+20 2 5550 0002"),
            ];
            foreach (var b in branches) db.Add(Branch.Create(T(b.En, b.Ar), T(b.AddressEn, b.AddressAr), PhoneNumber.Create(b.Phone).Value));
            db.AddRange(ExerciseLibrary.Missing([]));
            await db.SaveChangesAsync(ct);
            return true;
        });
    }

    /// <summary>Adds the default exercises the first clinic does not have yet, for a clinic created before they existed.</summary>
    public static async Task<int> AddMissingExercisesAsync(IServiceProvider root, CancellationToken ct)
    {
        Guid id;
        await using (var scope = root.CreateAsyncScope())
            id = await scope.ServiceProvider.GetRequiredService<NabdDbContext>().Tenants.Where(t => t.Slug == Slug).Select(t => t.Id).SingleAsync(ct);
        return await root.GetRequiredService<TenantRunner>().RunAsync(id, async services =>
        {
            var db = services.GetRequiredService<NabdDbContext>();
            var added = ExerciseLibrary.Missing(await db.Exercises.Select(e => e.Key).ToListAsync(ct)).ToList();
            db.AddRange(added);
            await db.SaveChangesAsync(ct);
            return added.Count;
        });
    }
}
