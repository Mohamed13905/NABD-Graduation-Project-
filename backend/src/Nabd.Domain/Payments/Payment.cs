using Nabd.Domain.Appointments;

namespace Nabd.Domain.Payments;

public enum PaymentMethod { Card, Wallet, Kiosk }
public enum PaymentStatus { Pending, Paid, Failed, Refunded }

public sealed record PaymentSucceeded(Guid PaymentId, Guid AppointmentId) : IDomainEvent;
public sealed record PaymentFailed(Guid PaymentId, Guid AppointmentId) : IDomainEvent;

/// <summary>One attempt to pay for an appointment. Card details never reach NABD.</summary>
public sealed class Payment : TenantAggregate
{
    private static readonly Error Settled = Error.Conflict("payment.already_settled", "This payment is already settled.");
    private static readonly Error NotPaid = Error.Conflict("payment.not_paid", "Only a paid payment can be refunded.");

    private Payment() { }

    public Guid AppointmentId { get; private set; }
    public Guid PatientId { get; private set; }
    public Money Amount { get; private set; } = null!;
    public PaymentMethod Method { get; private set; }
    public PaymentStatus Status { get; private set; }

    /// <summary>Our reference at Paymob. Finds this payment when the callback arrives.</summary>
    public string MerchantReference { get; private set; } = null!;
    public string? ProviderIntentionId { get; private set; }
    public string? ProviderOrderId { get; private set; }
    public string? ProviderTransactionId { get; private set; }
    public string? FailureReason { get; private set; }
    public DateTime? PaidAt { get; private set; }
    public DateTime? RefundedAt { get; private set; }

    /// <summary>True when money arrived for a booking that could not be confirmed, so staff must refund it.</summary>
    public bool NeedsRefund { get; private set; }

    public static Result<Payment> Start(Appointment appointment, PaymentMethod method, DateTime now)
    {
        if (!appointment.IsHeldAt(now)) return Error.Conflict("appointment.hold_expired", "Your hold has expired. Choose a time again.");
        var p = new Payment { AppointmentId = appointment.Id, PatientId = appointment.PatientId, Amount = appointment.Fee, Method = method };
        p.MerchantReference = $"nabd-{p.Id:N}";
        return p;
    }

    public void AttachProvider(string intentionId, string? orderId) => (ProviderIntentionId, ProviderOrderId) = (intentionId, orderId);

    /// <summary>Call only after the signature is verified. Repeated callbacks change nothing.</summary>
    public Result MarkPaid(string transactionId, long minorUnits, string currency, DateTime now)
    {
        if (Status is PaymentStatus.Paid or PaymentStatus.Refunded)
            return ProviderTransactionId == transactionId ? Result.Success() : Settled;
        if (minorUnits != Amount.MinorUnits || currency != Amount.Currency)
            return Error.Conflict("payment.amount_mismatch", "The paid amount does not match the fee.");
        // A declined attempt may be followed by a successful one on the same checkout page.
        (Status, ProviderTransactionId, PaidAt, FailureReason) = (PaymentStatus.Paid, transactionId, now, null);
        Raise(new PaymentSucceeded(Id, AppointmentId));
        return Result.Success();
    }

    public Result MarkFailed(string transactionId, string? reason)
    {
        if (Status is PaymentStatus.Paid or PaymentStatus.Refunded) return Settled;
        if (Status == PaymentStatus.Failed && ProviderTransactionId == transactionId) return Result.Success();
        (Status, ProviderTransactionId, FailureReason) = (PaymentStatus.Failed, transactionId, Text.Clean(reason));
        Raise(new PaymentFailed(Id, AppointmentId));
        return Result.Success();
    }

    public Result FlagForRefund()
    {
        if (Status != PaymentStatus.Paid) return NotPaid;
        NeedsRefund = true;
        return Result.Success();
    }

    public Result MarkRefunded(DateTime now)
    {
        if (Status != PaymentStatus.Paid) return NotPaid;
        (Status, RefundedAt, NeedsRefund) = (PaymentStatus.Refunded, now, false);
        return Result.Success();
    }
}

public enum WebhookProvider { Paymob, N8n }

/// <summary>
/// Remembers handled webhooks, so a repeated call is ignored.
/// Not tenant-scoped, because it is checked before the tenant is known. It holds no clinic data.
/// </summary>
public sealed class ProcessedWebhook : Entity
{
    private ProcessedWebhook() { }

    public WebhookProvider Provider { get; private set; }
    public string IdempotencyKey { get; private set; } = null!;

    public static Result<ProcessedWebhook> Record(WebhookProvider provider, string idempotencyKey)
    {
        if (Text.Clean(idempotencyKey) is not { Length: <= TextLength.Short } key)
            return Error.Validation("webhook.key", "A valid idempotency key is required.");
        return new ProcessedWebhook { Provider = provider, IdempotencyKey = key };
    }
}
