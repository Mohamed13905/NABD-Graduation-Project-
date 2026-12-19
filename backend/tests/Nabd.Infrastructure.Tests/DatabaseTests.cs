using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;
using Nabd.Domain.Appointments;
using Nabd.Domain.Common;
using Nabd.Domain.Conversations;
using Nabd.Domain.Engagement;
using Nabd.Domain.Patients;
using Nabd.Domain.Payments;
using Nabd.Domain.Records;
using Nabd.Domain.Tenants;
using Nabd.Domain.Tests;
using static Nabd.Domain.Tests.Samples;

namespace Nabd.Infrastructure.Tests;

public class DatabaseTests(DatabaseFixture fixture) : IClassFixture<DatabaseFixture>
{
    [Fact]
    public async Task Sql_server_sorts_ids_in_creation_order()
    {
        var ids = Enumerable.Range(0, 300).Select(_ => SequentialGuid.NewGuid()).ToList();
        ids.AddRange(Enumerable.Range(1, 50).Select(i => SequentialGuid.NewGuid(DateTimeOffset.UtcNow.AddDays(i))));
        await using var db = fixture.Open(null);
        var json = System.Text.Json.JsonSerializer.Serialize(Shuffled(ids));
        var sorted = await db.Database.SqlQuery<Guid>(
            $"SELECT CAST(value AS uniqueidentifier) AS Value FROM OPENJSON({json}) ORDER BY CAST(value AS uniqueidentifier)").ToListAsync();
        Assert.Equal(ids, sorted);
    }

    private static IEnumerable<Guid> Shuffled(List<Guid> ids) => ids.OrderBy(_ => Random.Shared.Next());

    [Fact]
    public void Every_table_is_tenant_filtered_except_the_two_global_ones()
    {
        using var db = fixture.Open(null);
        var open = db.Model.GetEntityTypes().Where(t => !t.IsOwned() && t.GetQueryFilter() is null).Select(t => t.ClrType);
        Assert.Equal([typeof(ProcessedWebhook), typeof(Tenant)], open.OrderBy(t => t.Name));
    }

    [Fact]
    public async Task Clinics_cannot_see_each_other()
    {
        var a = await fixture.CreateClinicAsync();
        var b = await fixture.CreateClinicAsync();
        await using (var db = fixture.Open(b.TenantId))
        {
            Assert.Equal(b.Patient.Id, (await db.Patients.SingleAsync()).Id);
            Assert.Null(await db.Patients.FirstOrDefaultAsync(p => p.Id == a.Patient.Id));
            Assert.Null(await db.Patients.FindAsync(a.Patient.Id));
            Assert.Equal(1, await db.Set<PatientCondition>().CountAsync());
        }

        await using var none = fixture.Open(null);
        Assert.Empty(await none.Patients.ToListAsync());
    }

    [Fact]
    public async Task Writes_need_the_right_clinic()
    {
        var a = await fixture.CreateClinicAsync();
        var b = await fixture.CreateClinicAsync();

        await using (var none = fixture.Open(null))
        {
            none.Add(Branch.Create(Text("X"), Text("X"), a.Branch.Phone));
            await Assert.ThrowsAsync<InvalidOperationException>(() => none.SaveChangesAsync());
        }

        await using var db = fixture.Open(b.TenantId);
        var foreign = await db.Branches.IgnoreQueryFilters().SingleAsync(x => x.Id == a.Branch.Id);
        foreign.SetActive(false);
        await Assert.ThrowsAsync<InvalidOperationException>(() => db.SaveChangesAsync());
    }

    [Fact]
    public async Task Database_refuses_a_link_to_another_clinics_patient()
    {
        var a = await fixture.CreateClinicAsync();
        var b = await fixture.CreateClinicAsync();
        await using var db = fixture.Open(b.TenantId);
        db.Add(Hold(b.Doctor, b.Specialty.Id, a.Patient.Id, b.Branch.Id));
        var error = await Assert.ThrowsAsync<DbUpdateException>(() => db.SaveChangesAsync());
        Assert.Equal(547, Assert.IsType<SqlException>(error.InnerException).Number);
    }

    [Fact]
    public async Task Two_clinics_cannot_share_a_knowledge_base()
    {
        var a = await fixture.CreateClinicAsync();
        var b = await fixture.CreateClinicAsync();
        await using var db = fixture.Open(b.TenantId);
        db.Add(Specialty("ent", a.Specialty.QdrantCollectionName));
        await IsDuplicate(() => db.SaveChangesAsync());
    }

    [Fact]
    public async Task Only_one_of_many_simultaneous_bookings_wins_and_cancelling_frees_the_time()
    {
        var c = await fixture.CreateClinicAsync();
        var patients = new List<Patient>();
        await using (var db = fixture.Open(c.TenantId))
        {
            for (var i = 0; i < 8; i++)
            {
                var user = Domain.Identity.User.Register(Email.Create($"p{i}@example.com").Value, Text("P"), "hash", Domain.Identity.UserRole.Patient);
                patients.Add(Patient.Create(user.Id, Text("P"), new(1990, 1, 1), Gender.Male, new(2027, 1, 1)).Value);
                db.AddRange(user, patients[i]);
            }

            await db.SaveChangesAsync();
        }

        async Task<bool> Book(Patient p)
        {
            await using var db = fixture.Open(c.TenantId);
            db.Add(Hold(c.Doctor, c.Specialty.Id, p.Id, c.Branch.Id));
            try
            {
                await db.SaveChangesAsync();
                return true;
            }
            catch (DbUpdateException e) when (e.InnerException is SqlException { Number: 2601 })
            {
                return false;
            }
        }

        var results = await Task.WhenAll(patients.Select(p => Task.Run(() => Book(p))));
        Assert.Single(results, won => won);

        await using (var db = fixture.Open(c.TenantId))
        {
            (await db.Appointments.SingleAsync()).Cancel(null, Now);
            await db.SaveChangesAsync();
        }

        Assert.True(await Book(patients[0]));
    }

    [Fact]
    public async Task Conversation_survives_a_round_trip_to_a_booked_appointment()
    {
        var c = await fixture.CreateClinicAsync();
        var chat = Conversation.Start(c.Patient.Id, c.Specialty, Language.Ar, Now).Value;
        await using (var db = fixture.Open(c.TenantId))
        {
            db.Add(chat);
            await db.SaveChangesAsync();
        }

        async Task Change(Func<Conversation, Persistence.NabdDbContext, Result> change)
        {
            await using var db = fixture.Open(c.TenantId);
            var loaded = await db.Conversations.Include(x => x.Messages).Include(x => x.Review).SingleAsync(x => x.Id == chat.Id);
            Assert.True(change(loaded, db).IsSuccess);
            await db.SaveChangesAsync();
        }

        await Change((x, _) => x.AddPatientMessage("عندي صداع", null, Guid.NewGuid(), Now));
        await Change((x, _) => x.AddAiReply("منذ متى؟", MessageKind.Question, [new("internal_medicine", "guide.pdf", "مقطع")], Now));
        await Change((x, _) => x.End(Now));
        await Change((x, _) => x.AttachAiSummary(Summary, Urgency.Urgent, []));
        await Change((x, _) => x.RequestAppointment(c.Doctor, "Examine", Now));
        var appointment = Hold(c.Doctor, c.Specialty.Id, c.Patient.Id, c.Branch.Id, chat.Id, hour: 2);
        await Change((x, db) =>
        {
            db.Add(appointment);
            return x.LinkAppointment(appointment);
        });
        await Change((x, db) =>
        {
            var a = db.Appointments.Single(a => a.Id == appointment.Id);
            Assert.True(a.Confirm(Now).IsSuccess);
            db.Add(Notification.ForReview(x, c.Patient.UserId).Value);
            return x.SyncAppointment(a);
        });

        await using var check = fixture.Open(c.TenantId);
        var saved = await check.Conversations.Include(x => x.Messages.OrderBy(m => m.Sequence)).Include(x => x.Review).SingleAsync(x => x.Id == chat.Id);
        Assert.Equal(["عندي صداع", "منذ متى؟"], saved.Messages.Select(m => m.Content));
        Assert.Equal("مقطع", saved.Messages.Last().Sources.Single().Excerpt);
        Assert.Equal(["headache"], saved.Review!.Symptoms);
        Assert.Equal(DateTimeKind.Utc, saved.EndedAt!.Value.Kind);
        Assert.Equal(350, (await check.Appointments.SingleAsync()).Fee.Amount);
        var status = await check.Database.SqlQuery<string>($"SELECT Status AS Value FROM Conversations WHERE Id = {chat.Id}").ToListAsync();
        Assert.Equal("appointment_confirmed", Assert.Single(status));
        Assert.Contains(fixture.Events.Sent, e => e is ConversationStatusChanged { Status: ConversationStatus.AppointmentConfirmed } s && s.ConversationId == chat.Id);
    }

    [Fact]
    public async Task Second_doctor_to_decide_is_refused()
    {
        var c = await fixture.CreateClinicAsync();
        var chat = Pending(c.Specialty, c.Patient.Id);
        await using (var db = fixture.Open(c.TenantId))
        {
            db.Add(chat);
            await db.SaveChangesAsync();
        }

        await using var first = fixture.Open(c.TenantId);
        await using var second = fixture.Open(c.TenantId);
        var one = await first.Conversations.Include(x => x.Review).SingleAsync(x => x.Id == chat.Id);
        var two = await second.Conversations.Include(x => x.Review).SingleAsync(x => x.Id == chat.Id);
        Assert.True(one.ConfirmAiResponse(c.Doctor, Now).IsSuccess);
        Assert.True(two.EditAiResponse(c.Doctor, "Different", Now).IsSuccess);
        await first.SaveChangesAsync();
        await Assert.ThrowsAsync<DbUpdateConcurrencyException>(() => second.SaveChangesAsync());
    }

    [Fact]
    public async Task Records_optional_values_and_webhook_keys_are_stored()
    {
        var c = await fixture.CreateClinicAsync();
        var key = Guid.NewGuid().ToString();
        await using (var db = fixture.Open(c.TenantId))
        {
            var patient = await db.Patients.SingleAsync();
            Assert.Null(patient.Insurance);
            patient.SetInsurance(InsurancePolicy.Create(Text("Insurer"), "P-1", 80, new(2028, 1, 1)).Value);
            db.Add(Prescription.Issue(patient.Id, c.Doctor, c.Specialty.Id, null, "Flu", null,
                [new("Paracetamol", "500 mg", "Twice daily", null, null)], [new("CBC", OrderedTestKind.Lab)], Now).Value);
            db.Add(ProcessedWebhook.Record(WebhookProvider.Paymob, key).Value);
            await db.SaveChangesAsync();
        }

        await using (var db = fixture.Open(c.TenantId))
        {
            Assert.Equal(80, (await db.Patients.SingleAsync()).Insurance!.CoveragePercent);
            var p = await db.Prescriptions.Include(x => x.Items).Include(x => x.Tests).SingleAsync();
            Assert.Equal(("Paracetamol", "CBC"), (p.Items.Single().Name, p.Tests.Single().Name));
            var doctor = await db.Doctors.Include(x => x.Schedules).Include(x => x.Specialties).SingleAsync();
            Assert.Equal(DayOfWeek.Sunday, doctor.Schedules.Single().Day);
            Assert.True(doctor.PractisesIn(c.Specialty.Id));
        }

        await using var again = fixture.Open(null);
        again.Add(ProcessedWebhook.Record(WebhookProvider.Paymob, key).Value);
        await IsDuplicate(() => again.SaveChangesAsync());
    }

    private static async Task IsDuplicate(Func<Task> save)
    {
        var error = await Assert.ThrowsAsync<DbUpdateException>(save);
        Assert.Equal(2601, Assert.IsType<SqlException>(error.InnerException).Number);
    }
}
