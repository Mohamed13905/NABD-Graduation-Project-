namespace Nabd.Domain.Common;

/// <summary>Column lengths shared by validation and the database mappings.</summary>
public static class TextLength
{
    public const int Key = 64;
    public const int Short = 200;
    public const int Medium = 1000;
    public const int Long = 4000;
}

internal static class Text
{
    /// <summary>Trims the text. Empty text becomes null.</summary>
    public static string? Clean(string? value) => string.IsNullOrWhiteSpace(value) ? null : value.Trim();

    public static bool IsKey(string? value) =>
        value is { Length: > 0 and <= TextLength.Key } && char.IsAsciiLetterLower(value[0])
        && value.All(c => char.IsAsciiLetterLower(c) || char.IsAsciiDigit(c) || c is '_' or '-');
}
