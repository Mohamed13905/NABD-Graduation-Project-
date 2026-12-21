using MediatR;
using Microsoft.AspNetCore.Mvc;
using Nabd.Application.Access;
using Nabd.Application.Records;
using Nabd.Domain.Common;
using Nabd.Domain.Records;

namespace Nabd.WebApi;

public sealed record ReviewDocumentRequest(string Comment);

internal static class RecordEndpoints
{
    /// <summary>Room for the form around the file itself.</summary>
    private const long MaxUploadBytes = MedicalFile.MaxBytes + 64 * 1024;

    private static readonly Dictionary<string, MedicalFileKind> Kinds = new()
    {
        ["lab"] = MedicalFileKind.Lab, ["radiology"] = MedicalFileKind.Radiology, ["document"] = MedicalFileKind.Document,
    };

    public static void MapRecords(this IEndpointRouteBuilder api)
    {
        // Patients get their own records. Doctors name a patient they may see, and get only their specialties' part.
        var records = api.MapGroup("").WithTags("Records").RequireAuthorization(Policies.Care);
        records.MapGet("/prescriptions", async (Guid? patientId, ISender s, CancellationToken ct) => (await s.Send(new ListPrescriptionsQuery(patientId), ct)).ToHttp()).Produces<PrescriptionDto[]>();
        records.MapPost("/prescriptions", async (IssuePrescriptionCommand c, ISender s, CancellationToken ct) => (await s.Send(c, ct)).ToHttp())
            .RequireAuthorization(Policies.Doctor).Produces<PrescriptionDto>();
        records.MapGet("/documents", async (Guid? patientId, ISender s, CancellationToken ct) => (await s.Send(new ListDocumentsQuery(patientId), ct)).ToHttp()).Produces<DocumentDto[]>();

        // Calls need a bearer token, which other sites cannot send, so no antiforgery token is needed.
        records.MapPost("/documents", async (IFormFile file, [FromForm] string? kind, [FromForm] string? specialtyKey, [FromForm] string? note, ISender s, CancellationToken ct) =>
        {
            if (!Kinds.TryGetValue(kind ?? "document", out var k)) return Error.Validation("document.kind", "Choose lab, radiology or document.").ToProblem();
            await using var content = file.OpenReadStream();
            return (await s.Send(new UploadDocumentCommand(k, specialtyKey, note, file.FileName, file.ContentType, content), ct)).ToHttp();
        }).RequireAuthorization(Policies.Patient).DisableAntiforgery().WithMetadata(new RequestSizeLimitAttribute(MaxUploadBytes))
            .RequireRateLimiting(ConversationEndpoints.RateLimit).Produces<DocumentDto>();

        records.MapPost("/documents/{id:guid}/review", async (Guid id, ReviewDocumentRequest r, ISender s, CancellationToken ct) =>
            (await s.Send(new ReviewDocumentCommand(id, r.Comment), ct)).ToHttp()).RequireAuthorization(Policies.Doctor).Produces<DocumentDto>();

        var admin = api.MapGroup("/admin/patients").WithTags("Admin").RequireAuthorization(Policies.Admin);
        admin.MapPut("/{id:guid}/insurance", async (Guid id, InsuranceDto insurance, ISender s, CancellationToken ct) =>
            (await s.Send(new SetInsuranceCommand(id, insurance), ct)).ToHttp()).Produces<PatientDto>();
        admin.MapDelete("/{id:guid}/insurance", async (Guid id, ISender s, CancellationToken ct) =>
            (await s.Send(new SetInsuranceCommand(id, null), ct)).ToHttp()).Produces<PatientDto>();
    }
}
