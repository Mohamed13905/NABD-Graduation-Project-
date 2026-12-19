using System.Text.RegularExpressions;

namespace Nabd.Domain.Common;

/// <summary>Text shown to people, in both languages.</summary>
public sealed record LocalizedText
{
    private LocalizedText(string en, string ar) => (En, Ar) = (en, ar);

    public string En { get; }
    public string Ar { get; }

    /// <summary>One language is enough. It is then used for both.</summary>
    public static Result<LocalizedText> Create(string? en, string? ar)
    {
        en = en?.Trim() ?? "";
        ar = ar?.Trim() ?? "";
        if (en.Length == 0 && ar.Length == 0)
            return Error.Validation("text.required", "Enter the text in Arabic or English.");
        return new LocalizedText(en.Length == 0 ? ar : en, ar.Length == 0 ? en : ar);
    }
}

public sealed partial record Email
{
    public const int MaxLength = 254;

    private Email(string value) => Value = value;

    public string Value { get; }

    public static Result<Email> Create(string? value)
    {
        var text = value?.Trim().ToLowerInvariant() ?? "";
        if (text.Length > MaxLength || !Pattern().IsMatch(text))
            return Error.Validation("email.invalid", "Enter a valid email address.");
        return new Email(text);
    }

    public override string ToString() => Value;

    [GeneratedRegex(@"^[^\s@]+@[^\s@]+\.[^\s@.]+$")]
    private static partial Regex Pattern();
}

/// <summary>Digits with an optional leading plus sign.</summary>
public sealed record PhoneNumber
{
    public const int MaxLength = 16;

    private PhoneNumber(string value) => Value = value;

    public string Value { get; }

    public static Result<PhoneNumber> Create(string? value)
    {
        var text = new string((value ?? "").Where(c => c is not (' ' or '-' or '(' or ')')).ToArray());
        var digits = text.StartsWith('+') ? text[1..] : text;
        if (digits.Length is < 7 or > 15 || !digits.All(char.IsAsciiDigit))
            return Error.Validation("phone.invalid", "Enter a valid phone number.");
        return new PhoneNumber(text);
    }

    public override string ToString() => Value;
}

public sealed record Money
{
    private Money(decimal amount, string currency) => (Amount, Currency) = (amount, currency);

    public decimal Amount { get; }
    public string Currency { get; }

    /// <summary>Paymob takes whole minor units, such as piastres.</summary>
    public long MinorUnits => (long)(Amount * 100);

    public static Result<Money> Create(decimal amount, string currency = "EGP")
    {
        if (amount is < 0 or > 10_000_000 || decimal.Round(amount, 2) != amount)
            return Error.Validation("money.invalid", "Enter a valid amount with at most two decimals.");
        if (currency is not { Length: 3 } || !currency.All(char.IsAsciiLetterUpper))
            return Error.Validation("money.currency", "Use a three-letter currency code.");
        return new Money(amount, currency);
    }
}
