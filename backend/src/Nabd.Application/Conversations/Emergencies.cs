using MediatR;
using Microsoft.EntityFrameworkCore;
using Nabd.Application.Access;
using Nabd.Domain.Common;
using Nabd.Domain.Conversations;
using Nabd.Domain.Engagement;
using Nabd.Domain.Identity;
using Nabd.Domain.Tenants;

namespace Nabd.Application.Conversations;

internal static class StaffQueries
{
    /// <summary>The user accounts of the doctors who practise in a specialty.</summary>
    public static IQueryable<Guid> DoctorUsers(this INabdDb db, Guid specialtyId) =>
        db.Doctors.Where(d => d.IsActive && d.Specialties.Any(s => s.SpecialtyId == specialtyId)).Select(d => d.UserId);

    public static IQueryable<User> Admins(this INabdDb db) =>
        db.Users.Where(u => u.IsActive && (u.Role == UserRole.Admin || u.Role == UserRole.PlatformAdmin));
}

/// <summary>Stops the chat and tells the staff. The caller saves, so the emergency and its alerts are stored together.</summary>
public sealed class EmergencyAlerts(INabdDb db, TimeProvider clock)
{
    private static readonly LocalizedText First = LocalizedText.Create(
        "Possible emergency in NABD AI Chat. Open the emergency list now.", "حالة طارئة محتملة في محادثة نبض AI. افتح قائمة الطوارئ الآن.").Value;
    private static readonly LocalizedText Second = LocalizedText.Create(
        "Nobody has responded to a possible emergency yet. Open the emergency list now.", "لم يستجب أحد بعد لحالة طارئة محتملة. افتح قائمة الطوارئ الآن.").Value;

    public async Task<Result> RaiseAsync(Conversation conversation, IReadOnlyCollection<string> signs, CancellationToken ct)
    {
        var guidance = conversation.Language == Language.En ? EmergencyRules.Guidance.En : EmergencyRules.Guidance.Ar;
        var raised = conversation.RaiseEmergency(guidance, signs, clock.GetUtcNow().UtcDateTime);
        if (raised.IsFailure) return raised;
        var users = await db.DoctorUsers(conversation.SpecialtyId).Union(db.Admins().Select(u => u.Id)).ToListAsync(ct);
        Notify(users, First, conversation.Id);
        return raised;
    }

    public void NotifyAgain(IEnumerable<Guid> admins, Guid conversationId) => Notify(admins, Second, conversationId);

    // Each notification gets its own copy of the text, because the database context tracks it with its owner.
    private void Notify(IEnumerable<Guid> users, LocalizedText text, Guid conversationId) =>
        db.Notifications.AddRange(users.Select(u => Notification.Create(u, NotificationKind.EmergencyAlert, LocalizedText.Create(text.En, text.Ar).Value, conversationId)));
}

public sealed record EmergencyDto(
    Guid ConversationId, string SpecialtyKey, string SpecialtyNameEn, string SpecialtyNameAr, Guid PatientId, string PatientNameEn, string PatientNameAr, string? PatientPhone,
    IReadOnlyCollection<string> WarningSigns, DateTime RaisedAt, DateTime? EscalatedAt, DateTime? AcknowledgedAt, string? AcknowledgedByEn, string? AcknowledgedByAr);

/// <summary>Emergencies nobody has answered yet, oldest first, then the ones answered in the last day.</summary>
public sealed record ListEmergenciesQuery : IRequest<Result<EmergencyDto[]>>;

public sealed record AcknowledgeEmergencyCommand(Guid ConversationId) : IRequest<Result>, IRetryOnConflict;

/// <summary>Sends the second alert for emergencies in this clinic that nobody answered in time.</summary>
public sealed record EscalateEmergenciesCommand(TimeSpan After) : IRequest<int>, IRetryOnConflict;

public sealed class EmergenciesHandler(INabdDb db, AccessRules access, ICurrentUser user, EmergencyAlerts alerts, IEmailQueue emails, TimeProvider clock) :
    IRequestHandler<ListEmergenciesQuery, Result<EmergencyDto[]>>,
    IRequestHandler<AcknowledgeEmergencyCommand, Result>,
    IRequestHandler<EscalateEmergenciesCommand, int>
{
    private DateTime Now => clock.GetUtcNow().UtcDateTime;

    public async Task<Result<EmergencyDto[]>> Handle(ListEmergenciesQuery q, CancellationToken ct)
    {
        var since = Now.AddDays(-1);
        var rows = await (from c in (await access.ConversationsAsync(ct)).AsNoTracking()
                          where c.EmergencyRaisedAt != null && (c.EmergencyAcknowledgedAt == null || c.EmergencyAcknowledgedAt >= since)
                          join p in db.Patients on c.PatientId equals p.Id
                          join u in db.Users on c.EmergencyAcknowledgedByUserId equals u.Id into seenBy
                          from u in seenBy.DefaultIfEmpty()
                          orderby c.EmergencyAcknowledgedAt != null, c.EmergencyRaisedAt, c.Id
                          select new { Conversation = c, c.Review!.WarningSigns, Patient = p, By = u }).ToListAsync(ct);
        return rows.Select(r => new EmergencyDto(
            r.Conversation.Id, r.Conversation.SpecialtyKey, r.Conversation.SpecialtyName.En, r.Conversation.SpecialtyName.Ar,
            r.Patient.Id, r.Patient.Name.En, r.Patient.Name.Ar, r.Patient.Phone?.Value, r.WarningSigns,
            r.Conversation.EmergencyRaisedAt!.Value, r.Conversation.EmergencyEscalatedAt, r.Conversation.EmergencyAcknowledgedAt,
            r.By?.DisplayName.En, r.By?.DisplayName.Ar)).ToArray();
    }

    public async Task<Result> Handle(AcknowledgeEmergencyCommand c, CancellationToken ct)
    {
        var conversation = await (await access.ConversationsAsync(ct)).FirstOrDefaultAsync(x => x.Id == c.ConversationId, ct);
        if (conversation is null) return ConversationErrors.NotFound;
        var result = conversation.AcknowledgeEmergency(user.UserId, Now);
        if (result.IsSuccess) await db.SaveChangesAsync(ct);
        return result;
    }

    public async Task<int> Handle(EscalateEmergenciesCommand c, CancellationToken ct)
    {
        var (now, limit) = (Now, Now - c.After);
        var waiting = await db.Conversations
            .Where(x => x.EmergencyRaisedAt <= limit && x.EmergencyAcknowledgedAt == null && x.EmergencyEscalatedAt == null).ToListAsync(ct);
        waiting = waiting.Where(x => x.TryEscalateEmergency(c.After, now)).ToList();
        if (waiting.Count == 0) return 0;

        var admins = await db.Admins().Select(u => new { u.Id, u.Email }).ToListAsync(ct);
        foreach (var conversation in waiting) alerts.NotifyAgain(admins.Select(a => a.Id), conversation.Id);
        await db.SaveChangesAsync(ct);
        // No patient or medical details, because email is not private.
        foreach (var admin in admins)
            emails.Enqueue(new(admin.Email.Value, "NABD: urgent action needed | نبض: مطلوب إجراء عاجل",
                "An alert in NABD has not been answered. Sign in and open the emergency list now.\n\nيوجد تنبيه في نبض لم يستجب له أحد. سجّل الدخول وافتح قائمة الطوارئ الآن."));
        return waiting.Count;
    }
}
