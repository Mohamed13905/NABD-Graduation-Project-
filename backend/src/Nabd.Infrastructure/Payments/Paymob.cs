using System.Globalization;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using Nabd.Application.Payments;
using Nabd.Domain.Common;
using Nabd.Domain.Payments;

namespace Nabd.Infrastructure.Payments;

public sealed class PaymobSettings
{
    public string SecretKey { get; init; } = "";
    public string PublicKey { get; init; } = "";
    public string HmacSecret { get; init; } = "";
    public string BaseUrl { get; init; } = "https://accept.paymob.com/";
    public string CheckoutUrl { get; init; } = "https://eg.checkout.paymob.com/";

    /// <summary>Public https address of /api/payments/paymob/webhook.</summary>
    public string CallbackUrl { get; init; } = "";

    /// <summary>Frontend page that patients return to. It only shows the result and never decides it.</summary>
    public string RedirectUrl { get; init; } = "";
    public IntegrationIdSettings IntegrationIds { get; init; } = new();

    public sealed class IntegrationIdSettings
    {
        public long? Card { get; init; }
        public long? Wallet { get; init; }
    }

    /// <summary>Kiosk payments are left out, because people pay them hours later and a time is only held for ten minutes.</summary>
    public IReadOnlyDictionary<PaymentMethod, long> Integrations => new[] { (PaymentMethod.Card, IntegrationIds.Card), (PaymentMethod.Wallet, IntegrationIds.Wallet) }
        .Where(x => x.Item2 is not null).ToDictionary(x => x.Item1, x => x.Item2!.Value);

    private string[] Required => [SecretKey, PublicKey, HmacSecret, CallbackUrl, RedirectUrl];

    public bool IsConfigured => Required.All(v => v.Length > 0) && Integrations.Count > 0;

    /// <summary>Half a setup would take money without confirming bookings, so it is refused at start-up.</summary>
    public bool IsValid => IsConfigured
        ? new[] { BaseUrl, CheckoutUrl, CallbackUrl, RedirectUrl }.All(u => Uri.TryCreate(u, UriKind.Absolute, out _))
        : Required.All(v => v.Length == 0) && Integrations.Count == 0;
}

/// <summary>Paymob's Intention API with its hosted checkout page.</summary>
public sealed class PaymobGateway(HttpClient http, IOptions<PaymobSettings> options, ILogger<PaymobGateway> logger) : IPaymentGateway
{
    private static readonly Error Unreachable = Error.Unavailable("payment.provider_unavailable", "The payment service is not available now. Try again.");
    private readonly PaymobSettings _settings = options.Value;

    public IReadOnlyCollection<PaymentMethod> Methods => _settings.IsConfigured ? [.. _settings.Integrations.Keys] : [];

    public async Task<Result<CheckoutSession>> StartAsync(CheckoutRequest r, CancellationToken ct)
    {
        var body = await PostAsync("v1/intention/", new
        {
            amount = r.Amount.MinorUnits,
            currency = r.Amount.Currency,
            payment_methods = new[] { _settings.Integrations[r.Method] },
            // No doctor or specialty here, because that would tell the payment company something about the patient's health.
            items = new[] { new { name = "Clinic appointment", amount = r.Amount.MinorUnits, quantity = 1 } },
            billing_data = new { first_name = Cut(r.FirstName), last_name = Cut(r.LastName), email = r.Email, phone_number = r.Phone },
            special_reference = r.Reference,
            expiration = Math.Max(60, (int)r.ExpiresIn.TotalSeconds),
            notification_url = _settings.CallbackUrl,
            redirection_url = _settings.RedirectUrl,
        }, ct);
        if (body is not { } json) return Unreachable;
        var (id, order, secret) = (Value(json, "id"), Value(json, "intention_order_id"), Value(json, "client_secret"));
        if (id.Length == 0 || order.Length == 0 || secret.Length == 0)
        {
            logger.LogError("Paymob's answer to a new intention has no id, order id or client secret.");
            return Unreachable;
        }

        return new CheckoutSession(id, order, $"{_settings.CheckoutUrl}?publicKey={Uri.EscapeDataString(_settings.PublicKey)}&clientSecret={Uri.EscapeDataString(secret)}");
    }

    public async Task<Result> RefundAsync(string transactionId, Money amount, CancellationToken ct)
    {
        if (!_settings.IsConfigured) return Error.Conflict("payment.not_configured", "Online payment is not set up.");
        var body = await PostAsync("api/acceptance/void_refund/refund",
            new { transaction_id = long.Parse(transactionId, CultureInfo.InvariantCulture), amount_cents = amount.MinorUnits }, ct);
        if (body is { } json && Value(json, "success") == "true") return Result.Success();
        return Error.Unavailable("payment.refund_failed", "Paymob did not confirm the refund. Check the payment in the Paymob dashboard before you try again.");
    }

    private async Task<JsonElement?> PostAsync(string path, object body, CancellationToken ct)
    {
        try
        {
            using var request = new HttpRequestMessage(HttpMethod.Post, path) { Content = JsonContent.Create(body) };
            request.Headers.Authorization = new AuthenticationHeaderValue("Token", _settings.SecretKey);
            using var response = await http.SendAsync(request, ct);
            if (response.IsSuccessStatusCode) return await response.Content.ReadFromJsonAsync<JsonElement>(ct);
            // The answer may repeat the patient's details, so only the status is logged.
            logger.LogError("Paymob answered {Status} to {Path}. Check the keys and integration ids.", (int)response.StatusCode, path);
        }
        catch (Exception e) when (e is HttpRequestException or JsonException || (e is OperationCanceledException && !ct.IsCancellationRequested))
        {
            logger.LogError(e, "Calling Paymob at {Path} failed.", path);
        }

        return null;
    }

    private static string Cut(string text) => text.Length <= 50 ? text : text[..50];

    internal static string Value(JsonElement json, params string[] path)
    {
        foreach (var name in path)
            if (json.ValueKind != JsonValueKind.Object || !json.TryGetProperty(name, out json)) return "";
        return json.ValueKind switch
        {
            JsonValueKind.String => json.GetString()!,
            JsonValueKind.Null => "",
            _ => json.GetRawText(),
        };
    }
}

/// <summary>Checks the HMAC-SHA512 signature of Paymob's "transaction processed" callback.</summary>
public sealed class PaymobCallbackReader(IOptions<PaymobSettings> options)
{
    /// <summary>Paymob's order. The values are joined without separators.</summary>
    private static readonly string[][] SignedFields =
    [
        ["amount_cents"], ["created_at"], ["currency"], ["error_occured"], ["has_parent_transaction"], ["id"], ["integration_id"], ["is_3d_secure"],
        ["is_auth"], ["is_capture"], ["is_refunded"], ["is_standalone_payment"], ["is_voided"], ["order", "id"], ["owner"], ["pending"],
        ["source_data", "pan"], ["source_data", "sub_type"], ["source_data", "type"], ["success"],
    ];

    private static readonly Error BadSignature = Error.Unauthorized("webhook.signature", "The signature is not valid.");
    private readonly PaymobSettings _settings = options.Value;

    public Result<PaymentCallback> Read(JsonElement transaction, string? signature)
    {
        if (!_settings.IsConfigured || signature is not { Length: 128 }) return BadSignature;
        signature = signature.ToLowerInvariant();
        var signed = string.Concat(SignedFields.Select(f => PaymobGateway.Value(transaction, f)));
        var expected = Convert.ToHexString(HMACSHA512.HashData(Encoding.UTF8.GetBytes(_settings.HmacSecret), Encoding.UTF8.GetBytes(signed))).ToLowerInvariant();
        if (!CryptographicOperations.FixedTimeEquals(Encoding.ASCII.GetBytes(expected), Encoding.UTF8.GetBytes(signature))) return BadSignature;

        // Patients see a valid signature for their own payment when they are sent back. As the values have no separators, digits could be moved
        // from one field to the next without breaking it. A known integration id and a real date keep the fields where they belong.
        var created = Text("created_at");
        if (!long.TryParse(Text("integration_id"), NumberStyles.None, CultureInfo.InvariantCulture, out var integration) || !_settings.Integrations.Values.Contains(integration)
            || created.Length < 10 || !DateOnly.TryParseExact(created[..10], "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var day) || day.Year < 2000
            || !long.TryParse(Text("amount_cents"), NumberStyles.None, CultureInfo.InvariantCulture, out var amount)
            || !long.TryParse(Text("id"), NumberStyles.None, CultureInfo.InvariantCulture, out _)
            || PaymobGateway.Value(transaction, "order", "id") is not { Length: > 0 } order)
            return Error.Validation("webhook.payload", "The callback is not a transaction.");

        return new PaymentCallback(signature, order, Text("id"), amount, Text("currency"), Is("success") && !Is("error_occured"), Is("pending"),
            Is("is_auth"), Is("is_capture"), Is("has_parent_transaction"), Is("is_voided"), Is("is_refunded"));

        string Text(string name) => PaymobGateway.Value(transaction, name);
        bool Is(string name) => Text(name) == "true";
    }
}
