using System.Globalization;
using System.Text;
using System.Text.RegularExpressions;
using Nabd.Domain.Tenants;

namespace Nabd.Domain.Conversations;

/// <summary>What the fixed rules found in one message. The signs are in the conversation's language.</summary>
public sealed record EmergencyCheck(Urgency Urgency, IReadOnlyCollection<string> Signs);

/// <summary>
/// Fixed Arabic and English emergency rules. They run before the AI and do not depend on it. The same list is in the n8n workflow,
/// which also reads voice notes and images. Change both together.
/// The list needs a clinician's approval before real patients use it.
/// </summary>
public static partial class EmergencyRules
{
    private static readonly (string En, string Ar, Regex Pattern)[] Signs =
    [
        ("Chest pain", "ألم في الصدر", Rule(@"\bchest (pain|pressure|tightness)|\b(pain|pressure|tightness) in (my |the )?chest|\bchest (hurts|is tight)|(الم|وجع|ضغط|ضيق)( \S+)? (في |ف )?(بال|ال|ب)?صدر|صدري (بي?وجع|يولم|يوجع|واجع)")),
        ("Breathing difficulty", "صعوبة في التنفس", Rule(@"\b(can'?t|cannot|can not|unable to|hard to|difficulty|trouble|struggling to) (breathe|breathing)|\bshort(ness)? of breath|\bgasping|\bchoking|ضيق (في |ف )?(ال)?(تنفس|نفس)|صعوبه (في |ف )?(ال)?تنفس|(قادره?|عارفه?|استطيع|اقدر)( علي| ان)? (ال)?[تا]?تنفس|(قادره?|عارفه?) اخد نفس|اختناق|بتخنق")),
        ("Possible stroke", "علامات محتملة لجلطة دماغية", Rule(@"\bface (is )?droop|\bslurred speech|\b(weakness|numbness) (on|in|of) (one|the left|the right|my left|my right) (side|arm|leg)|\bone[- ]sided (weakness|numbness)|\bsudden(ly)? (weakness|numbness|confusion|vision loss|blind)|(تنميل|ضعف|شلل|خدر) .{0,20}(نصف|نص|جانب|ناحيه|جهه)|(اعوجاج|اعوج) .{0,10}(الوجه|وجه|الفم|وش)|ثقل .{0,6}(الكلام|اللسان|لسان)")),
        ("Fainting or seizure", "إغماء أو تشنجات", Rule(@"\bfaint(ed|ing)\b|\bpassed out|\bunconscious|\bunresponsive|\bseizure|\bconvulsi|(فقد|فقدت|فقدان) ?(ال)?وعي|اغما|اغمي|مغمي|تشنج|غيبوبه")),
        ("Severe bleeding", "نزيف شديد", Rule(@"\b(severe|heavy|uncontrolled) bleeding|\bbleeding (heavily|a lot)|\bbleeding.{0,12}(won'?t|not|doesn'?t) stop|\b(vomit|cough|throw)(ing|ed)?( up)? blood|نزيف (شديد|حاد|لا يتوقف|مش بيقف|جامد)|(تقيو|قي|ترجيع|برجع|كحه|بكح|سعال|بصق) ?(ال|ب)?دم")),
        ("Severe allergic reaction", "حساسية شديدة", Rule(@"\banaphyla|\b(throat|tongue|lips?|face) (is |are )?swell|\bswollen (throat|tongue|lips?|face)|(تورم|ورم) .{0,8}(الوجه|وجه|اللسان|لسان|الحلق|حلق|الشفاه|وش|زور)|حساسيه (شديده|مفرطه)")),
        ("Risk of self-harm", "خطر إيذاء النفس", Rule(@"\bsuicid|\bkill myself|\bend my life|\b(hurt|harm) myself|\bwant to die|انتحار|انتحر|اقتل نفسي|اموت نفسي|ايذا نفسي|اذي نفسي|انهي حياتي")),
        ("Poisoning or overdose", "تسمم أو جرعة زائدة", Rule(@"\boverdos|\bpoison(ed|ing)\b|\btook too many (pills|tablets)|تسمم|جرعه زايده|(حبوب|برشام|اقراص) كتير")),
        ("Sudden worst headache", "أسوأ صداع مفاجئ", Rule(@"\bworst headache|\bthunderclap|اسوا صداع")),
    ];

    /// <summary>
    /// "No chest pain" is not a warning. Only words right before the sign count as a denial, so "no energy and chest pain" still raises it.
    /// </summary>
    private static readonly Regex Denied = Rule(@"(^|\s)(no|not|without|never had|deny|denies|don'?t have|do not have|didn'?t have|haven'?t had|doesn'?t have|لا يوجد|لا توجد|ما ?عنديش|معنديش|مفيش|مافيش|بدون|من غير|لا اعاني|ليس لدي|ليس عندي)( (any|a|an|اي|من|عندي))*\s*$");

    /// <summary>Shown at once when an emergency is found.</summary>
    public static readonly LocalizedText Guidance = LocalizedText.Create(
        "This could be an emergency. Call 123 for an ambulance or go to the nearest emergency department now. Do not wait for a reply here. This chat has stopped, and your conversation will go to a doctor for review.",
        "قد تكون هذه حالة طارئة. اتصل بالإسعاف على 123 أو توجه إلى أقرب قسم طوارئ الآن، ولا تنتظر ردًا هنا. توقفت هذه المحادثة، وسيتم عرضها على طبيب للمراجعة.").Value;

    public static EmergencyCheck Check(string? text, Language language)
    {
        var clean = Normalize(text ?? "");
        var found = Signs.Where(s => s.Pattern.Matches(clean).Any(m => !Denied.IsMatch(clean[Math.Max(0, m.Index - 40)..m.Index])))
            .Select(s => language == Language.En ? s.En : s.Ar).ToArray();
        if (found.Length > 0) return new(Urgency.Emergency, found);
        return new(BloodPressure().Matches(clean).Any(IsVeryHigh) ? Urgency.Urgent : Urgency.Routine, []);
    }

    /// <summary>180/120 or near it, when the two numbers look like blood pressure and not a date.</summary>
    private static bool IsVeryHigh(Match m)
    {
        var (high, low) = (int.Parse(m.Groups[1].Value, CultureInfo.InvariantCulture), int.Parse(m.Groups[2].Value, CultureInfo.InvariantCulture));
        return high <= 300 && low is >= 40 and <= 200 && high > low && (high >= 180 || low >= 120);
    }

    /// <summary>Makes different ways of typing the same word equal: hamza forms, vowel marks, Arabic digits and invisible direction marks.</summary>
    private static string Normalize(string text)
    {
        // Runes replace broken characters, which string normalization refuses.
        var valid = string.Concat(text.EnumerateRunes()).ToLowerInvariant().Normalize(NormalizationForm.FormKC);
        var b = new StringBuilder(valid.Length);
        foreach (var c in valid)
            switch (c)
            {
                case >= '\u064B' and <= '\u065F' or '\u0670' or '\u0640' or 'ء':
                case >= '\u200B' and <= '\u200F' or >= '\u202A' and <= '\u202E' or >= '\u2066' and <= '\u2069' or '\uFEFF': break;
                case 'أ' or 'إ' or 'آ' or 'ٱ': b.Append('ا'); break;
                case 'ى' or 'ئ': b.Append('ي'); break;
                case 'ؤ': b.Append('و'); break;
                case 'ة': b.Append('ه'); break;
                case '\u2018' or '\u2019': b.Append('\''); break;
                case >= '٠' and <= '٩': b.Append((char)('0' + c - '٠')); break;
                default: b.Append(c); break;
            }

        return Spaces().Replace(b.ToString(), " ");
    }

    private static Regex Rule(string pattern) => new(pattern, RegexOptions.CultureInvariant | RegexOptions.Compiled);

    [GeneratedRegex(@"[^\S\n]+")]
    private static partial Regex Spaces();

    [GeneratedRegex(@"(?<![0-9])([0-9]{2,3})\s*[/\\]\s*([0-9]{2,3})(?![0-9])")]
    private static partial Regex BloodPressure();
}
