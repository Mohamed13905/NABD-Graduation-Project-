namespace Nabd.Domain.Conversations;

public enum ReviewDecision { ConfirmAiResponse, EditAiResponse, RequestPatientAppointment }

/// <summary>The structured summary n8n sends when a conversation ends.</summary>
public sealed record AiSummary(
    string Overview,
    string PreliminaryAssessment,
    string ResponseForPatient,
    IReadOnlyCollection<string> Symptoms,
    IReadOnlyCollection<string> MedicalHistory,
    IReadOnlyCollection<string> Answers,
    IReadOnlyCollection<string> Measurements,
    IReadOnlyCollection<string> Recommendations,
    IReadOnlyCollection<string> WarningSigns);

/// <summary>What the doctor sees and decides. Changed only through its <see cref="Conversation"/>.</summary>
public sealed class ConversationReview : TenantEntity
{
    private ConversationReview() { }
    internal ConversationReview(Guid conversationId) => ConversationId = conversationId;

    public Guid ConversationId { get; private set; }

    /// <summary>Empty means any doctor in the specialty may review it.</summary>
    public Guid? AssignedDoctorId { get; private set; }

    public const int MaxSummaryAttempts = 3;
    public static readonly TimeSpan SummaryRetryAfter = TimeSpan.FromMinutes(2);

    /// <summary>How often the AI was asked for a summary. Doctors can decide without one.</summary>
    public int SummaryAttempts { get; private set; }
    public DateTime? SummaryRequestedAt { get; private set; }

    /// <summary>False while the summary is on its way, or when the AI failed. Doctors can still use the transcript.</summary>
    public bool HasAiSummary => Overview is not null;
    public string? Overview { get; private set; }
    public string? PreliminaryAssessment { get; private set; }
    public List<string> Symptoms { get; private set; } = [];
    public List<string> MedicalHistory { get; private set; } = [];
    public List<string> Answers { get; private set; } = [];
    public List<string> Measurements { get; private set; } = [];
    public List<string> Recommendations { get; private set; } = [];
    public List<string> WarningSigns { get; private set; } = [];

    /// <summary>Written by the AI for the patient. Never changed after a decision.</summary>
    public string? OriginalAiResponse { get; private set; }
    public string? EditedResponse { get; private set; }
    public ReviewDecision? Decision { get; private set; }
    public string? DecisionReason { get; private set; }
    public Guid? ReviewedByDoctorId { get; private set; }
    public DateTime? ReviewedAt { get; private set; }

    /// <summary>The only AI-related answer a patient may receive. Empty until a doctor decides.</summary>
    public string? ResponseForPatient => Decision switch
    {
        ReviewDecision.ConfirmAiResponse => OriginalAiResponse,
        ReviewDecision.EditAiResponse => EditedResponse,
        _ => null,
    };

    internal void AssignTo(Guid doctorId) => AssignedDoctorId = doctorId;

    internal void MarkSummaryRequested(DateTime now) => (SummaryAttempts, SummaryRequestedAt) = (SummaryAttempts + 1, now);

    internal void SetSummary(AiSummary s)
    {
        (Overview, PreliminaryAssessment, OriginalAiResponse) = (s.Overview.Trim(), Text.Clean(s.PreliminaryAssessment), Text.Clean(s.ResponseForPatient));
        Symptoms = Lines(s.Symptoms);
        MedicalHistory = Lines(s.MedicalHistory);
        Answers = Lines(s.Answers);
        Measurements = Lines(s.Measurements);
        Recommendations = Lines(s.Recommendations);
        // Signs found by the backend's own rules stay, even if the AI missed them.
        WarningSigns = Lines(WarningSigns.Concat(s.WarningSigns));
    }

    internal void AddWarningSigns(IEnumerable<string> signs) => WarningSigns = Lines(WarningSigns.Concat(signs));

    internal void Decide(ReviewDecision decision, Guid doctorId, string? editedResponse, string? reason, DateTime now) =>
        (Decision, ReviewedByDoctorId, EditedResponse, DecisionReason, ReviewedAt) = (decision, doctorId, editedResponse, reason, now);

    private static List<string> Lines(IEnumerable<string> items) => items.Select(Text.Clean).OfType<string>().Distinct().ToList();
}
