using System.Net;
using System.Net.Http.Json;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

namespace Nabd.WebApi.Tests;

/// <summary>Stands in for Paymob's servers. It answers NABD's calls and signs callbacks the way Paymob documents.</summary>
internal sealed class FakePaymob : HttpMessageHandler
{
    public const long IntegrationId = 4345907;
    public static readonly string HmacSecret = Guid.NewGuid().ToString("N");

    private static long _order = 265_000_000;

    public JsonElement LastRequest { get; private set; }
    public long LastOrder { get; private set; }
    public bool RefuseRefunds { get; set; }

    protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
    {
        Assert.Equal("Token egy_sk_test", request.Headers.Authorization!.ToString());
        LastRequest = await request.Content!.ReadFromJsonAsync<JsonElement>(cancellationToken);
        if (request.RequestUri!.AbsolutePath == "/v1/intention/")
        {
            LastOrder = Interlocked.Increment(ref _order);
            return new(HttpStatusCode.Created) { Content = JsonContent.Create(new { id = $"pi_test_{LastOrder}", intention_order_id = LastOrder, client_secret = $"egy_csk_test_{LastOrder}" }) };
        }

        Assert.Equal("/api/acceptance/void_refund/refund", request.RequestUri.AbsolutePath);
        return new(HttpStatusCode.OK) { Content = JsonContent.Create(new { success = !RefuseRefunds, pending = false }) };
    }

    /// <summary>The address and body of a callback. By default the payment succeeded.</summary>
    public string Callback(long order, Dictionary<string, object?>? changes, out object body)
    {
        var t = new SortedDictionary<string, object?>(StringComparer.Ordinal)
        {
            ["amount_cents"] = 35000, ["created_at"] = "2026-12-20T11:33:44.592345", ["currency"] = "EGP", ["error_occured"] = false, ["has_parent_transaction"] = false,
            ["id"] = order + 1_000_000_000, ["integration_id"] = IntegrationId, ["is_3d_secure"] = true, ["is_auth"] = false, ["is_capture"] = false, ["is_refunded"] = false,
            ["is_standalone_payment"] = true, ["is_voided"] = false, ["owner"] = 302852, ["pending"] = false, ["success"] = true,
        };
        foreach (var (key, value) in changes ?? []) t[key] = value;
        string Text(string name) => t[name] is bool b ? (b ? "true" : "false") : t[name]!.ToString()!;
        var signed = string.Concat(new[]
        {
            "amount_cents", "created_at", "currency", "error_occured", "has_parent_transaction", "id", "integration_id", "is_3d_secure", "is_auth", "is_capture",
            "is_refunded", "is_standalone_payment", "is_voided",
        }.Select(Text)) + order + Text("owner") + Text("pending") + "2346" + "MasterCard" + "card" + Text("success");
        t["order"] = new { id = order, merchant_order_id = "not signed, so never trusted" };
        t["source_data"] = new { pan = "2346", sub_type = "MasterCard", type = "card" };
        body = new { type = "TRANSACTION", obj = t };
        return $"/api/payments/paymob/webhook?hmac={Sign(HmacSecret, signed)}";
    }

    public static string Sign(string secret, string text) =>
        Convert.ToHexString(HMACSHA512.HashData(Encoding.UTF8.GetBytes(secret), Encoding.UTF8.GetBytes(text))).ToLowerInvariant();
}
