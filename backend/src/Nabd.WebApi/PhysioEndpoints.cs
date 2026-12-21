using MediatR;
using Nabd.Application.Physiotherapy;

namespace Nabd.WebApi;

public sealed record ConfirmPhysioSessionRequest(string? Comment);

internal static class PhysioEndpoints
{
    /// <summary>Patients need a confirmed or completed physical therapy visit, and doctors a physical therapy specialty.</summary>
    public static void MapPhysio(this IEndpointRouteBuilder api)
    {
        var physio = api.MapGroup("/physio").WithTags("Physiotherapy").RequireAuthorization(Policies.Care);
        physio.MapGet("/exercises", async (ISender s, CancellationToken ct) => (await s.Send(new ListExercisesQuery(), ct)).ToHttp()).Produces<ExerciseDto[]>();

        physio.MapGet("/prescriptions", async (Guid? patientId, ISender s, CancellationToken ct) =>
            (await s.Send(new ListExercisePrescriptionsQuery(patientId), ct)).ToHttp()).Produces<ExercisePrescriptionDto[]>();
        physio.MapPost("/prescriptions", async (PrescribeExerciseCommand c, ISender s, CancellationToken ct) => (await s.Send(c, ct)).ToHttp())
            .RequireAuthorization(Policies.Doctor).Produces<ExercisePrescriptionDto>();

        physio.MapGet("/sessions", async (Guid? patientId, ISender s, CancellationToken ct) =>
            (await s.Send(new ListPhysioSessionsQuery(patientId), ct)).ToHttp()).Produces<PhysioSessionDto[]>();
        physio.MapPost("/sessions", async (LogPhysioSessionCommand c, ISender s, CancellationToken ct) => (await s.Send(c, ct)).ToHttp())
            .RequireAuthorization(Policies.Patient).RequireRateLimiting(ConversationEndpoints.RateLimit).Produces<PhysioSessionDto>();
        physio.MapPost("/sessions/{id:guid}/confirm", async (Guid id, ConfirmPhysioSessionRequest r, ISender s, CancellationToken ct) =>
            (await s.Send(new ConfirmPhysioSessionCommand(id, r.Comment), ct)).ToHttp()).RequireAuthorization(Policies.Doctor).Produces<PhysioSessionDto>();
    }
}
