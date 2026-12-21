using Nabd.Domain.Common;

namespace Nabd.Domain.Physiotherapy;

/// <summary>The exercises every clinic starts with. The angles are the range the camera expects for a correct rep.</summary>
public static class ExerciseLibrary
{
    private sealed record Entry(string Key, string En, string Ar, string HowEn, string HowAr, string? Joint = null, int Min = 0, int Max = 0);

    private static readonly Entry[] Entries =
    [
        new("shoulder_raise", "Shoulder raise", "رفع الكتف",
            "Stand straight and raise your arm to the side up to shoulder level, then lower it slowly.",
            "قف مستقيمًا وارفع ذراعك إلى الجانب حتى مستوى الكتف، ثم أنزلها ببطء.", "right_shoulder", 10, 90),
        new("squat", "Squat", "سكوات",
            "Keep your back straight and bend your knees as if sitting on a chair, then stand up.",
            "حافظ على استقامة ظهرك واثنِ ركبتيك كأنك تجلس على كرسي، ثم قف.", "right_knee", 70, 170),
        new("knee_extension", "Knee extension", "فرد الركبة",
            "Sit on a chair and straighten one knee fully, hold for a moment, then lower it.",
            "اجلس على كرسي وافرد ركبتك تمامًا، اثبت لحظة، ثم أنزلها.", "right_knee", 90, 180),
        new("neck_tilt", "Neck tilt", "ميل الرقبة",
            "Tilt your head slowly towards one shoulder, hold, then return to the centre.",
            "أمِل رأسك ببطء نحو أحد كتفيك، اثبت، ثم عد إلى المنتصف."),
    ];

    public static IReadOnlyCollection<string> Keys => [.. Entries.Select(e => e.Key)];

    /// <summary>New exercises for the keys a clinic does not have yet.</summary>
    public static IEnumerable<Exercise> Missing(IReadOnlyCollection<string> existingKeys)
    {
        foreach (var e in Entries.Where(e => !existingKeys.Contains(e.Key)))
        {
            var exercise = Exercise.Create(e.Key, LocalizedText.Create(e.En, e.Ar).Value, LocalizedText.Create(e.HowEn, e.HowAr).Value).Value;
            if (e.Joint is not null) exercise.SetTracking(e.Joint, e.Min, e.Max);
            yield return exercise;
        }
    }
}
