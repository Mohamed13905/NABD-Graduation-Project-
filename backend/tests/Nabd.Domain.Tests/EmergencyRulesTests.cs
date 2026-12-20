using Nabd.Domain.Conversations;
using Nabd.Domain.Records;
using Nabd.Domain.Tenants;

namespace Nabd.Domain.Tests;

public class EmergencyRulesTests
{
    [Theory]
    [InlineData("I have chest pain")]
    [InlineData("pressure in my chest since morning")]
    [InlineData("I can’t breathe")]
    [InlineData("shortness of breath")]
    [InlineData("numbness in my left arm")]
    [InlineData("he passed out")]
    [InlineData("bleeding that won't stop")]
    [InlineData("my throat is swelling")]
    [InlineData("I want to kill myself")]
    [InlineData("I took too many pills")]
    [InlineData("worst headache of my life")]
    [InlineData("no energy and chest pain")]
    [InlineData("عندي ألم في الصدر")]
    [InlineData("عندي أَلَم شديد في صدري")]
    [InlineData("صدري بيوجعني")]
    [InlineData("مش قادر أتنفس")]
    [InlineData("ضيق في التنفس")]
    [InlineData("تنميل في نص وشي الشمال")]
    [InlineData("أغمي عليا امبارح")]
    [InlineData("نزيف شديد")]
    [InlineData("برجع دم")]
    [InlineData("تورم في اللسان")]
    [InlineData("بفكر في الانتحار")]
    [InlineData("أخدت جرعة زائدة")]
    [InlineData("أسوأ صداع في حياتي")]
    [InlineData("ألم\u200f في\u200f الصدر")]
    [InlineData("chest pain \ud800")]
    public void Finds_emergencies(string text) => Assert.Equal(Urgency.Emergency, EmergencyRules.Check(text, Language.Ar).Urgency);

    [Theory]
    [InlineData("I have had a mild headache for two days")]
    [InlineData("I do not have chest pain")]
    [InlineData("No chest pain, only a cough")]
    [InlineData("مفيش ألم في الصدر")]
    [InlineData("عندي كحة وزكام")]
    [InlineData("لا يوجد ضيق في التنفس")]
    [InlineData("my visit is on 12/10/2026")]
    [InlineData("ضغطي 120/80")]
    [InlineData("")]
    [InlineData(null)]
    public void Leaves_normal_messages_alone(string? text) => Assert.Equal(Urgency.Routine, EmergencyRules.Check(text, Language.Ar).Urgency);

    [Theory]
    [InlineData("185/115")]
    [InlineData("ضغطي ١٨٠/١٢٠")]
    [InlineData("it was 150 / 120 today")]
    public void Very_high_blood_pressure_is_urgent(string text) => Assert.Equal(Urgency.Urgent, EmergencyRules.Check(text, Language.Ar).Urgency);

    [Fact]
    public void Signs_use_the_language_of_the_conversation()
    {
        Assert.Equal(["Chest pain", "Fainting or seizure"], EmergencyRules.Check("chest pain then I fainted", Language.En).Signs);
        Assert.Equal(["ألم في الصدر"], EmergencyRules.Check("chest pain", Language.Ar).Signs);
    }

    [Fact]
    public void Each_message_has_one_answer_and_missed_messages_are_remembered()
    {
        var chat = Samples.Chat(Samples.Specialty());
        var first = chat.Messages.Single();
        var reply = chat.AddAiReply("Since when?", MessageKind.Question, [], Samples.Now, first.Id).Value;
        Assert.Same(reply, chat.AddAiReply("Again", MessageKind.Question, [], Samples.Now, first.Id).Value);
        Assert.True(chat.IsAnswered(first.Id));

        var missed = chat.AddPatientMessage("two days", null, Guid.NewGuid(), Samples.Now).Value;
        var last = chat.AddPatientMessage("and fever", null, Guid.NewGuid(), Samples.Now).Value;
        Assert.Equal([missed, last], chat.UnansweredUpTo(last));
        Assert.Equal([first], chat.UnansweredUpTo(first));
    }

    [Fact]
    public void Files_must_be_what_they_claim()
    {
        Assert.True(FileSignature.Matches("image/webp", "RIFF\0\0\0\0WEBP"u8));
        Assert.False(FileSignature.Matches("image/webp", "RIFF\0\0\0\0WAVE"u8));
        Assert.True(FileSignature.Matches("audio/mp4", "\0\0\0\u0020ftypM4A "u8));
        Assert.False(FileSignature.Matches("image/jpeg", "<html>"u8));
        Assert.False(FileSignature.Matches("application/pdf", "%P"u8));
        Assert.False(FileSignature.Matches("text/html", "<html>"u8));
    }
}
