using System.Text.Json;
using MediatR;
using Microsoft.AspNetCore.Mvc;
using Nabd.Application.Appointments;
using Nabd.Application.Live;
using Nabd.Application.Payments;
using Nabd.Application.Queue;
using Nabd.Domain.Payments;
using Nabd.Infrastructure.Payments;

namespace Nabd.WebApi;

public sealed record RescheduleRequest(Guid BranchId, DateTime StartsAt);
public sealed record CancelRequest(string? Reason);
public sealed record DoctorRequest(Guid? DoctorId);

internal static class BookingEndpoints
{
    private const int MaxCallbackBytes = 64 * 1024;

    public static void MapBooking(this IEndpointRouteBuilder api)
    {
        var open = api.MapGroup("/doctors/{id:guid}").WithTags("Appointments").AllowAnonymous();
        open.MapGet("/dates", async (Guid id, Guid? branchId, ISender s, CancellationToken ct) => (await s.Send(new ListDatesQuery(id, branchId), ct)).ToHttp()).Produces<DateOnly[]>();
        open.MapGet("/slots", async (Guid id, Guid? branchId, DateOnly date, ISender s, CancellationToken ct) => (await s.Send(new ListSlotsQuery(id, branchId, date), ct)).ToHttp()).Produces<SlotDto[]>();

        var appointments = api.MapGroup("/appointments").WithTags("Appointments").RequireAuthorization();
        appointments.MapPost("/hold", async (HoldAppointmentCommand c, ISender s, CancellationToken ct) => (await s.Send(c, ct)).ToHttp()).RequireAuthorization(Policies.Patient).Produces<AppointmentDto>();
        appointments.MapGet("/mine", async (ISender s, CancellationToken ct) => (await s.Send(new ListMyAppointmentsQuery(), ct)).ToHttp()).RequireAuthorization(Policies.Patient).Produces<AppointmentDto[]>();
        appointments.MapGet("", async (DateOnly? from, DateOnly? to, Guid? doctorId, ISender s, CancellationToken ct) => (await s.Send(new ListAppointmentsQuery(from, to, doctorId), ct)).ToHttp()).RequireAuthorization(Policies.Staff).Produces<AppointmentDto[]>();
        appointments.MapGet("/{id:guid}", async (Guid id, ISender s, CancellationToken ct) => (await s.Send(new GetAppointmentQuery(id), ct)).ToHttp()).Produces<AppointmentDto>();
        appointments.MapPost("/{id:guid}/reschedule", async (Guid id, RescheduleRequest r, ISender s, CancellationToken ct) => (await s.Send(new RescheduleAppointmentCommand(id, r.BranchId, r.StartsAt), ct)).ToHttp()).Produces<AppointmentDto>();
        appointments.MapPost("/{id:guid}/cancel", async (Guid id, CancelRequest r, ISender s, CancellationToken ct) => (await s.Send(new CancelAppointmentCommand(id, r.Reason), ct)).ToHttp()).Produces<AppointmentDto>();
        appointments.MapPost("/{id:guid}/complete", async (Guid id, ISender s, CancellationToken ct) => (await s.Send(new CloseAppointmentCommand(id, Attended: true), ct)).ToHttp()).RequireAuthorization(Policies.Staff).Produces<AppointmentDto>();
        appointments.MapPost("/{id:guid}/no-show", async (Guid id, ISender s, CancellationToken ct) => (await s.Send(new CloseAppointmentCommand(id, Attended: false), ct)).ToHttp()).RequireAuthorization(Policies.Staff).Produces<AppointmentDto>();

        var queue = api.MapGroup("/queue").WithTags("Queue").RequireAuthorization();
        queue.MapPost("/check-in", async (CheckInCommand c, ISender s, CancellationToken ct) => (await s.Send(c, ct)).ToHttp()).Produces<Guid>();
        queue.MapGet("/mine", async (ISender s, CancellationToken ct) => (await s.Send(new GetMyTicketsQuery(), ct)).ToHttp()).RequireAuthorization(Policies.Patient).Produces<MyTicketDto[]>();
        queue.MapGet("", async (Guid? doctorId, ISender s, CancellationToken ct) => (await s.Send(new GetQueueQuery(doctorId), ct)).ToHttp()).RequireAuthorization(Policies.Staff).Produces<QueueEntryDto[]>();
        queue.MapPost("/next", async (DoctorRequest r, ISender s, CancellationToken ct) => (await s.Send(new CallNextCommand(r.DoctorId), ct)).ToHttp()).RequireAuthorization(Policies.Staff);
        foreach (var step in Enum.GetValues<QueueStep>())
            queue.MapPost($"/{{id:guid}}/{step.ToString().ToLowerInvariant()}", async (Guid id, ISender s, CancellationToken ct) => (await s.Send(new MoveTicketCommand(id, step), ct)).ToHttp()).RequireAuthorization(Policies.Staff);

        var notifications = api.MapGroup("/notifications").WithTags("Notifications").RequireAuthorization();
        notifications.MapGet("", async (ISender s, CancellationToken ct) => (await s.Send(new ListNotificationsQuery(), ct)).ToHttp()).Produces<NotificationListDto>();
        notifications.MapPost("/{id:guid}/read", async (Guid id, ISender s, CancellationToken ct) => (await s.Send(new ReadNotificationCommand(id), ct)).ToHttp());
    }

    public static void MapPayments(this IEndpointRouteBuilder api)
    {
        var payments = api.MapGroup("/payments").WithTags("Payments").RequireAuthorization();
        payments.MapGet("/methods", (IPaymentGateway gateway) => Results.Ok(gateway.Methods)).RequireAuthorization(Policies.Patient).Produces<PaymentMethod[]>();
        payments.MapPost("/checkout", async (CheckoutCommand c, ISender s, CancellationToken ct) => (await s.Send(c, ct)).ToHttp()).RequireAuthorization(Policies.Patient).Produces<CheckoutDto>();
        payments.MapGet("/{id:guid}", async (Guid id, ISender s, CancellationToken ct) => (await s.Send(new GetPaymentQuery(id), ct)).ToHttp()).Produces<PaymentDto>();
        payments.MapPost("/paymob/webhook", ReceivePaymobAsync).AllowAnonymous()
            .WithMetadata(new FindsItsOwnClinic(), new RequestSizeLimitAttribute(MaxCallbackBytes)).WithSummary("Called by Paymob only. Needs a valid HMAC-SHA512 signature.");

        var refunds = api.MapGroup("/admin").WithTags("Admin").RequireAuthorization(Policies.Admin);
        refunds.MapGet("/refunds", async (ISender s, CancellationToken ct) => (await s.Send(new ListRefundsQuery(), ct)).ToHttp()).Produces<RefundDto[]>();
        refunds.MapPost("/payments/{id:guid}/refund", async (Guid id, ISender s, CancellationToken ct) => (await s.Send(new RefundPaymentCommand(id), ct)).ToHttp());
    }

    private static async Task<IResult> ReceivePaymobAsync(
        JsonElement body, string? hmac, PaymobCallbackReader reader, PaymentCallbacks callbacks, ILogger<PaymobCallbackReader> logger, CancellationToken ct)
    {
        // Paymob also sends saved-card tokens here. NABD does not use them.
        if (body.ValueKind != JsonValueKind.Object || !body.TryGetProperty("obj", out var transaction)
            || !body.TryGetProperty("type", out var type) || type.ValueKind != JsonValueKind.String || type.GetString() != "TRANSACTION") return Results.NoContent();
        var callback = reader.Read(transaction, hmac);
        if (callback.IsFailure)
        {
            logger.LogWarning("A payment callback was refused ({Code}). If it came from Paymob, check Paymob:HmacSecret and the integration ids.", callback.Error.Code);
            return callback.Error.ToProblem();
        }

        // Any other answer than success makes Paymob send the callback again, which is what we want after an error.
        await callbacks.HandleAsync(callback.Value, ct);
        return Results.NoContent();
    }
}
