using Nabd.Domain.Appointments;
using Nabd.Domain.Catalogue;
using Nabd.Domain.Common;
using Nabd.Domain.Conversations;
using Nabd.Domain.Doctors;
using Nabd.Domain.Tenants;

namespace Nabd.Domain.Tests;

/// <summary>Ready-made valid objects. Also linked into the database tests.</summary>
internal static class Samples
{
    public static readonly DateTime Now = new(2027, 1, 10, 9, 0, 0, DateTimeKind.Utc);
    public static readonly AiSummary Summary = new(
        "Headache for two days", "Possible tension headache", "Rest and drink water.",
        ["headache", " headache ", ""], ["none"], ["No fever"], ["BP 120/80"], ["Rest"], ["blurred vision"]);

    public static LocalizedText Text(string en) => LocalizedText.Create(en, "نص").Value;

    public static Specialty Specialty(string key = "internal_medicine", string? collection = null, SpecialtyModule module = SpecialtyModule.None)
    {
        var s = Catalogue.Specialty.Create(key, Text(key), Text("About"), "Heart", module).Value;
        Assert.True(s.ConfigureAi(true, collection ?? $"nabd_{key}", null).IsSuccess);
        return s;
    }

    public static Doctor Doctor(Specialty specialty, Guid? userId = null)
    {
        var d = Doctors.Doctor.Create(userId ?? Guid.NewGuid(), Text("Dr Test"), Text("Consultant"), Text("Bio"), 10, Money.Create(350).Value).Value;
        d.AssignSpecialty(specialty);
        return d;
    }

    public static Conversation Chat(Specialty specialty, Guid? patientId = null)
    {
        var c = Conversation.Start(patientId ?? Guid.NewGuid(), specialty, Language.Ar, Now).Value;
        Assert.True(c.AddPatientMessage("عندي صداع", null, Guid.NewGuid(), Now).IsSuccess);
        return c;
    }

    /// <summary>Ended, summarised and waiting for a doctor.</summary>
    public static Conversation Pending(Specialty specialty, Guid? patientId = null)
    {
        var c = Chat(specialty, patientId);
        Assert.True(c.End(Now).IsSuccess);
        Assert.True(c.AttachAiSummary(Summary, Urgency.Urgent, []).IsSuccess);
        return c;
    }

    public static Appointment Hold(Doctor doctor, Guid specialtyId, Guid? patientId = null, Guid? branchId = null, Guid? conversationId = null, int hour = 1) =>
        Appointment.Hold(patientId ?? Guid.NewGuid(), doctor, specialtyId, branchId ?? Guid.NewGuid(), Now.AddHours(hour), 30, conversationId, Now).Value;

    public static void Fails(Result result, string code)
    {
        Assert.True(result.IsFailure);
        Assert.Equal(code, result.Error.Code);
    }
}
