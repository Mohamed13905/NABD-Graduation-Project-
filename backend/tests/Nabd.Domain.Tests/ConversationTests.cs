using Nabd.Domain.Catalogue;
using Nabd.Domain.Conversations;
using Nabd.Domain.Engagement;
using Nabd.Domain.Tenants;
using static Nabd.Domain.Tests.Samples;

namespace Nabd.Domain.Tests;

public class ConversationTests
{
    private readonly Specialty _specialty = Specialty();

    [Fact]
    public void Specialty_is_locked_when_the_conversation_starts()
    {
        var chat = Chat(_specialty);
        _specialty.ConfigureAi(true, "another_collection", null);
        Assert.Equal("nabd_internal_medicine", chat.QdrantCollectionName);
        Assert.Equal(_specialty.Id, chat.SpecialtyId);
    }

    [Fact]
    public void Cannot_start_when_the_specialty_has_no_ai()
    {
        _specialty.ConfigureAi(false, null, null);
        Fails(Conversation.Start(Guid.NewGuid(), _specialty, Language.Ar, Now), "conversation.ai_unavailable");
    }

    [Fact]
    public void Reply_with_another_specialtys_source_is_discarded_whole()
    {
        var chat = Chat(_specialty);
        MessageSource[] mixed = [new("internal_medicine", "a.pdf", "x"), new("ent", "b.pdf", "y")];
        Fails(chat.AddAiReply("Answer", MessageKind.Question, mixed, Now), "conversation.specialty_leak");
        Assert.Single(chat.Messages);
        chat.End(Now);
        Fails(chat.AttachAiSummary(Summary, Urgency.Routine, mixed), "conversation.specialty_leak");
        Assert.False(chat.Review!.HasAiSummary);
    }

    [Fact]
    public void Ending_keeps_the_transcript_and_refuses_new_messages()
    {
        var chat = Chat(_specialty);
        Assert.True(chat.End(Now).IsSuccess);
        Assert.Equal(ConversationStatus.PendingDoctorReview, chat.Status);
        Fails(chat.AddPatientMessage("more", null, Guid.NewGuid(), Now), "conversation.ended");
        Fails(chat.AddAiReply("late", MessageKind.Question, [], Now), "conversation.ended");
        Fails(chat.End(Now), "conversation.ended");
        Assert.Single(chat.Messages);
    }

    [Fact]
    public void Retried_message_is_stored_once()
    {
        var chat = Chat(_specialty);
        var id = Guid.NewGuid();
        var first = chat.AddPatientMessage("hello", null, id, Now).Value;
        Assert.Same(first, chat.AddPatientMessage("hello", null, id, Now).Value);
        Assert.Equal(2, chat.MessageCount);
    }

    [Fact]
    public void Emergency_shows_advice_stops_the_chat_and_goes_to_doctors()
    {
        var chat = Chat(_specialty);
        Assert.True(chat.RaiseEmergency("اتصل بـ 123", ["chest pain"], Now).IsSuccess);
        var advice = chat.Messages.Last();
        Assert.Equal((MessageKind.EmergencyGuidance, true), (advice.Kind, advice.IsVisibleToPatient));
        Assert.Equal((Urgency.Emergency, ConversationStatus.PendingDoctorReview, EndReason.Emergency), (chat.Urgency, chat.Status, chat.EndReason));
        Assert.Contains(chat.DomainEvents, e => e is EmergencyRaised);

        // A later AI summary can neither lower the urgency nor drop the warning sign.
        Assert.True(chat.AttachAiSummary(Summary, Urgency.Routine, []).IsSuccess);
        Assert.Equal(Urgency.Emergency, chat.Urgency);
        Assert.Equal(["chest pain", "blurred vision"], chat.Review!.WarningSigns);
    }

    [Fact]
    public void Unanswered_emergency_escalates_once()
    {
        var wait = TimeSpan.FromMinutes(5);
        var chat = Chat(_specialty);
        chat.RaiseEmergency("Call 123", [], Now);
        Assert.False(chat.TryEscalateEmergency(wait, Now.AddMinutes(4)));
        Assert.True(chat.TryEscalateEmergency(wait, Now.AddMinutes(5)));
        Assert.False(chat.TryEscalateEmergency(wait, Now.AddMinutes(6)));

        var answered = Chat(_specialty);
        answered.RaiseEmergency("Call 123", [], Now);
        answered.AcknowledgeEmergency(Guid.NewGuid(), Now);
        Assert.False(answered.TryEscalateEmergency(wait, Now.AddMinutes(9)));
    }

    [Fact]
    public void Confirm_releases_the_original_response()
    {
        var chat = Pending(_specialty);
        var doctor = Doctor(_specialty);
        Assert.Null(chat.Review!.ResponseForPatient);
        Assert.True(chat.ConfirmAiResponse(doctor, Now).IsSuccess);
        Assert.Equal(ConversationStatus.Confirmed, chat.Status);
        Assert.Equal((doctor.Id, Now), (chat.Review.ReviewedByDoctorId!.Value, chat.Review.ReviewedAt!.Value));
        Assert.Equal("Rest and drink water.", chat.Review.ResponseForPatient);
        Assert.Equal(ReviewTexts.Confirmed, Notification.ForReview(chat, Guid.NewGuid()).Value.Body.En);
    }

    [Fact]
    public void Edit_releases_only_the_edited_response_and_keeps_both()
    {
        var chat = Pending(_specialty);
        Assert.True(chat.EditAiResponse(Doctor(_specialty), "See a doctor if it continues.", Now).IsSuccess);
        Assert.Equal(ConversationStatus.Edited, chat.Status);
        Assert.Equal("See a doctor if it continues.", chat.Review!.ResponseForPatient);
        Assert.Equal("Rest and drink water.", chat.Review.OriginalAiResponse);
        var notice = Notification.ForReview(chat, Guid.NewGuid()).Value;
        Assert.Equal(ReviewTexts.Edited, notice.Body.En);
        Assert.Equal(chat.Id, notice.ConversationId);
    }

    [Fact]
    public void Requested_appointment_follows_the_booking()
    {
        var chat = Pending(_specialty);
        var doctor = Doctor(_specialty);
        Assert.True(chat.RequestAppointment(doctor, "Needs an examination", Now).IsSuccess);
        Assert.Equal(ConversationStatus.AppointmentRequired, chat.Status);
        Assert.Null(chat.Review!.ResponseForPatient);
        Assert.Equal(ReviewTexts.AppointmentRequired, Notification.ForReview(chat, Guid.NewGuid()).Value.Body.En);

        Fails(chat.LinkAppointment(Hold(doctor, _specialty.Id)), "conversation.appointment_mismatch");

        var expired = Hold(doctor, _specialty.Id, chat.PatientId, conversationId: chat.Id);
        Assert.True(chat.LinkAppointment(expired).IsSuccess);
        Assert.Equal(ConversationStatus.AppointmentPending, chat.Status);
        expired.Expire(Now.AddMinutes(11));
        chat.SyncAppointment(expired);
        Assert.Equal(ConversationStatus.AppointmentRequired, chat.Status);

        var booked = Hold(doctor, _specialty.Id, chat.PatientId, conversationId: chat.Id);
        chat.LinkAppointment(booked);
        chat.SyncAppointment(booked);
        Assert.Equal(ConversationStatus.AppointmentPending, chat.Status);
        booked.Confirm(Now);
        chat.SyncAppointment(booked);
        Assert.Equal(ConversationStatus.AppointmentConfirmed, chat.Status);
    }

    [Fact]
    public void Only_an_allowed_doctor_can_review_and_only_once()
    {
        var chat = Pending(_specialty);
        var ent = Doctor(Specialty("ent"));
        var assigned = Doctor(_specialty);
        var other = Doctor(_specialty);
        var inactive = Doctor(_specialty);
        inactive.SetActive(false);

        Fails(chat.ConfirmAiResponse(ent, Now), "doctor.wrong_specialty");
        Fails(chat.EditAiResponse(ent, "x", Now), "doctor.wrong_specialty");
        Fails(chat.RequestAppointment(ent, "x", Now), "doctor.wrong_specialty");
        Fails(chat.ConfirmAiResponse(inactive, Now), "doctor.inactive");
        Fails(chat.AssignReviewer(ent), "doctor.wrong_specialty");
        Assert.True(chat.CanBeReviewedBy(other));
        chat.AssignReviewer(assigned);
        Assert.False(chat.CanBeReviewedBy(other));
        Fails(chat.ConfirmAiResponse(other, Now), "review.assigned");
        Assert.True(chat.ConfirmAiResponse(assigned, Now).IsSuccess);
        Fails(chat.EditAiResponse(assigned, "x", Now), "review.not_pending");
    }

    [Fact]
    public void Without_an_ai_summary_a_doctor_can_still_answer_but_not_confirm()
    {
        var chat = Chat(_specialty);
        Fails(chat.ConfirmAiResponse(Doctor(_specialty), Now), "review.not_pending");
        chat.End(Now);
        Fails(chat.ConfirmAiResponse(Doctor(_specialty), Now), "review.no_ai_response");
        Assert.True(chat.EditAiResponse(Doctor(_specialty), "My advice", Now).IsSuccess);
        Fails(chat.AttachAiSummary(Summary, Urgency.Routine, []), "review.not_pending");
    }

    [Fact]
    public void Ai_assessment_is_stored_but_hidden_from_the_patient()
    {
        var chat = Chat(_specialty);
        Assert.True(chat.AddAiReply("Any fever?", MessageKind.Question, [], Now).Value.IsVisibleToPatient);
        Assert.False(chat.AddAiReply("Probably flu", MessageKind.Assessment, [], Now).Value.IsVisibleToPatient);
        Assert.Equal(3, chat.Messages.Count);
    }

    [Fact]
    public void Edit_must_change_the_ai_response()
    {
        var chat = Pending(_specialty);
        Fails(chat.EditAiResponse(Doctor(_specialty), " Rest and drink water. ", Now), "review.unchanged");
        Fails(chat.EditAiResponse(Doctor(_specialty), new string('x', 4001), Now), "review.response");
        Assert.Equal(ConversationStatus.PendingDoctorReview, chat.Status);
    }

    [Fact]
    public void Summary_is_asked_for_a_few_times_with_a_pause()
    {
        var chat = Chat(_specialty);
        Assert.False(chat.TryStartAiSummary(Now));
        Assert.True(chat.End(Now).IsSuccess);
        Assert.True(chat.TryStartAiSummary(Now));
        Assert.False(chat.TryStartAiSummary(Now.AddMinutes(1)));
        Assert.True(chat.TryStartAiSummary(Now.AddMinutes(2)));
        Assert.True(chat.TryStartAiSummary(Now.AddMinutes(4)));
        Assert.False(chat.TryStartAiSummary(Now.AddHours(1)));
        Assert.True(chat.AttachAiSummary(Summary, Urgency.Routine, []).IsSuccess);
        Assert.False(Pending(_specialty).TryStartAiSummary(Now));
    }
}
