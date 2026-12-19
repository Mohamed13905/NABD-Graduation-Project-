using MediatR;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Nabd.Application.Access;
using Nabd.Application.Appointments;
using Nabd.Domain.Appointments;
using Nabd.Domain.Common;
using Nabd.Domain.Payments;

namespace Nabd.Application.Payments;

public sealed record CheckoutRequest(
    string Reference, Money Amount, PaymentMethod Method, string FirstName, string LastName, string Email, string Phone, TimeSpan ExpiresIn);

public sealed record CheckoutSession(string IntentionId, string OrderId, string Url);

/// <summary>A callback whose signature is verified. Every value here is covered by the signature. Key is the same for repeated deliveries.</summary>
public sealed record PaymentCallback(
    string Key, string OrderId, string TransactionId, long MinorUnits, string Currency,
    bool Success, bool Pending, bool IsAuthOnly, bool IsCapture, bool HasParent, bool IsVoided, bool IsRefunded);

/// <summary>The payment provider. Card details go straight to its own page and never reach NABD.</summary>
public interface IPaymentGateway
{
    /// <summary>Empty when no payment account is set up.</summary>
    IReadOnlyCollection<PaymentMethod> Methods { get; }
    Task<Result<CheckoutSession>> StartAsync(CheckoutRequest request, CancellationToken ct);
    Task<Result> RefundAsync(string transactionId, Money amount, CancellationToken ct);
}

public sealed record PaymentDto(
    Guid Id, Guid AppointmentId, decimal Amount, string Currency, PaymentMethod Method, PaymentStatus Status, bool NeedsRefund, DateTime? PaidAt, AppointmentStatus AppointmentStatus);

/// <summary>Send the patient to the address. A free visit has no payment and no address, and is confirmed at once.</summary>
public sealed record CheckoutDto(Guid? PaymentId, string? CheckoutUrl, AppointmentStatus AppointmentStatus);

public sealed record RefundDto(Guid PaymentId, Guid AppointmentId, string PatientNameEn, string PatientNameAr, decimal Amount, string Currency, DateTime? PaidAt);

public sealed record CheckoutCommand(Guid AppointmentId, PaymentMethod Method) : IRequest<Result<CheckoutDto>>;

public sealed class CheckoutHandler(INabdDb db, AccessRules access, IPaymentGateway gateway, BookingChanges changes, TimeProvider clock)
    : IRequestHandler<CheckoutCommand, Result<CheckoutDto>>
{
    public async Task<Result<CheckoutDto>> Handle(CheckoutCommand c, CancellationToken ct)
    {
        var now = clock.GetUtcNow().UtcDateTime;
        var appointment = await (await access.AppointmentsAsync(ct)).FirstOrDefaultAsync(a => a.Id == c.AppointmentId, ct);
        if (appointment is null) return AppointmentErrors.NotFound;
        var started = Payment.Start(appointment, c.Method, now);
        if (started.IsFailure) return started.Error;
        if (appointment.Fee.Amount == 0)
        {
            appointment.Confirm(now);
            await changes.ConfirmedAsync(appointment, ct);
            await db.SaveChangesAsync(ct);
            return new CheckoutDto(null, null, appointment.Status);
        }

        if (!gateway.Methods.Contains(c.Method)) return Error.Conflict("payment.method_unavailable", "This payment method is not available.");
        var patient = await db.Patients.AsNoTracking().SingleAsync(p => p.Id == appointment.PatientId, ct);
        if (patient.Phone is null) return Error.Conflict("patient.phone_required", "Add your phone number to your profile before paying.");
        var email = await db.Users.Where(u => u.Id == patient.UserId).Select(u => u.Email).SingleAsync(ct);

        var payment = started.Value;
        var names = patient.Name.En.Split(' ', 2, StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
        var session = await gateway.StartAsync(new(payment.MerchantReference, payment.Amount, payment.Method, names[0], names[^1],
            email.Value, patient.Phone.Value, appointment.HoldExpiresAt!.Value - now), ct);
        if (session.IsFailure) return session.Error;
        payment.AttachProvider(session.Value.IntentionId, session.Value.OrderId);
        db.Payments.Add(payment);
        await db.SaveChangesAsync(ct);
        return new CheckoutDto(payment.Id, session.Value.Url, appointment.Status);
    }
}

public sealed record GetPaymentQuery(Guid Id) : IRequest<Result<PaymentDto>>;

/// <summary>Payments that staff still have to return, oldest first.</summary>
public sealed record ListRefundsQuery : IRequest<Result<IReadOnlyCollection<RefundDto>>>;

public sealed class PaymentQueriesHandler(INabdDb db, AccessRules access)
    : IRequestHandler<GetPaymentQuery, Result<PaymentDto>>, IRequestHandler<ListRefundsQuery, Result<IReadOnlyCollection<RefundDto>>>
{
    public async Task<Result<PaymentDto>> Handle(GetPaymentQuery q, CancellationToken ct)
    {
        var appointments = await access.AppointmentsAsync(ct);
        var found = await (from p in db.Payments.AsNoTracking()
                           join a in appointments on p.AppointmentId equals a.Id
                           where p.Id == q.Id
                           select new PaymentDto(p.Id, a.Id, p.Amount.Amount, p.Amount.Currency, p.Method, p.Status, p.NeedsRefund, p.PaidAt, a.Status)).FirstOrDefaultAsync(ct);
        return found is null ? Error.NotFound("payment.not_found", "Payment not found.") : found;
    }

    public async Task<Result<IReadOnlyCollection<RefundDto>>> Handle(ListRefundsQuery q, CancellationToken ct) =>
        await (from p in db.Payments.AsNoTracking()
               join x in db.Patients on p.PatientId equals x.Id
               where p.NeedsRefund
               orderby p.PaidAt
               select new RefundDto(p.Id, p.AppointmentId, x.Name.En, x.Name.Ar, p.Amount.Amount, p.Amount.Currency, p.PaidAt)).ToArrayAsync(ct);
}

/// <summary>Returns the full amount through the provider. Only for payments on the refund list, and only when an admin asks.</summary>
public sealed record RefundPaymentCommand(Guid Id) : IRequest<Result>;

public sealed class RefundPaymentHandler(INabdDb db, IPaymentGateway gateway, BookingChanges changes, TimeProvider clock) : IRequestHandler<RefundPaymentCommand, Result>
{
    public async Task<Result> Handle(RefundPaymentCommand c, CancellationToken ct)
    {
        var payment = await db.Payments.FirstOrDefaultAsync(p => p.Id == c.Id, ct);
        if (payment is null) return Error.NotFound("payment.not_found", "Payment not found.");
        if (!payment.NeedsRefund) return Error.Conflict("payment.refund_not_due", "This payment is not waiting for a refund.");
        var refunded = await gateway.RefundAsync(payment.ProviderTransactionId!, payment.Amount, ct);
        if (refunded.IsFailure) return refunded;

        // The money has moved, so from here on a closed browser must not stop the record.
        payment.MarkRefunded(clock.GetUtcNow().UtcDateTime);
        await changes.NotifyAsync(await db.Appointments.SingleAsync(a => a.Id == payment.AppointmentId, CancellationToken.None), Notice.Refunded, true, false, CancellationToken.None);
        try
        {
            await db.SaveChangesAsync(CancellationToken.None);
        }
        catch (DbUpdateConcurrencyException)
        {
            // The provider's own callback recorded the refund first.
        }

        return Result.Success();
    }
}

/// <summary>Finds the clinic a verified callback belongs to, and handles it there.</summary>
public sealed class PaymentCallbacks(INabdDb db, TenantRunner runner, ILogger<PaymentCallbacks> logger)
{
    public async Task HandleAsync(PaymentCallback callback, CancellationToken ct)
    {
        // Found by the order id, which the signature covers. The merchant reference in the callback is not signed and is never used.
        var clinic = await db.Payments.IgnoreQueryFilters().Where(p => p.ProviderOrderId == callback.OrderId).Select(p => (Guid?)p.TenantId).FirstOrDefaultAsync(ct);
        if (clinic is null)
        {
            logger.LogWarning("A signed payment callback names order {OrderId}, which NABD did not create.", callback.OrderId);
            return;
        }

        await runner.RunAsync(clinic.Value, s => s.GetRequiredService<ISender>().Send(new RecordPaymentCommand(callback), ct));
    }
}

/// <summary>The only way a paid booking becomes confirmed.</summary>
public sealed record RecordPaymentCommand(PaymentCallback Callback) : IRequest<Result>, IRetryOnConflict;

public sealed class RecordPaymentHandler(INabdDb db, BookingChanges changes, TimeProvider clock, ILogger<RecordPaymentHandler> logger) : IRequestHandler<RecordPaymentCommand, Result>
{
    public async Task<Result> Handle(RecordPaymentCommand command, CancellationToken ct)
    {
        var (c, now) = (command.Callback, clock.GetUtcNow().UtcDateTime);
        if (await db.ProcessedWebhooks.AnyAsync(w => w.Provider == WebhookProvider.Paymob && w.IdempotencyKey == c.Key, ct)) return Result.Success();
        db.ProcessedWebhooks.Add(ProcessedWebhook.Record(WebhookProvider.Paymob, c.Key).Value);
        var payment = await db.Payments.SingleAsync(p => p.ProviderOrderId == c.OrderId, ct);
        var appointment = await db.Appointments.SingleAsync(a => a.Id == payment.AppointmentId, ct);

        if (c is { Success: true, Pending: false, IsCapture: false } && (c.HasParent || c.IsVoided))
        {
            // Money going back, whether an admin refunded it here or in the provider's dashboard.
            if (c.MinorUnits != payment.Amount.MinorUnits) logger.LogWarning("Payment {PaymentId} was partly refunded. Check it in the Paymob dashboard.", payment.Id);
            else if (payment.MarkRefunded(now).IsSuccess) await changes.NotifyAsync(appointment, Notice.Refunded, true, false, ct);
        }
        else if (c is { Success: true, Pending: false, IsAuthOnly: false, IsRefunded: false, HasParent: false })
        {
            await PaidAsync(payment, appointment, c, now, ct);
        }
        else if (c is { Success: false, Pending: false, HasParent: false })
        {
            payment.MarkFailed(c.TransactionId, "Declined by the payment provider.");
        }

        await db.SaveChangesAsync(ct);
        return Result.Success();
    }

    private async Task PaidAsync(Payment payment, Appointment appointment, PaymentCallback c, DateTime now, CancellationToken ct)
    {
        if (payment.Status is PaymentStatus.Paid or PaymentStatus.Refunded)
        {
            if (payment.ProviderTransactionId != c.TransactionId)
                logger.LogError("Payment {PaymentId} was paid twice. Refund transaction {TransactionId} in the Paymob dashboard.", payment.Id, c.TransactionId);
            return;
        }

        var paid = payment.MarkPaid(c.TransactionId, c.MinorUnits, c.Currency, now);
        if (paid.IsFailure)
        {
            logger.LogError("Payment {PaymentId} was not accepted ({Code}). Check transaction {TransactionId} in the Paymob dashboard.", payment.Id, paid.Error.Code, c.TransactionId);
            return;
        }

        // An appointment that is already confirmed was paid for through another checkout page.
        if (appointment.Status == AppointmentStatus.Held && appointment.Confirm(now).IsSuccess)
        {
            await changes.ConfirmedAsync(appointment, ct);
            return;
        }

        payment.FlagForRefund();
        await changes.NotifyAsync(appointment, Notice.PaidTooLate, true, false, ct);
    }
}
