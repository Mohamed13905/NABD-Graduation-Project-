namespace Nabd.Domain.Records;

/// <summary>Checks that a file really is what its type says, from its first bytes. Browsers can send any type they like.</summary>
public static class FileSignature
{
    public const int Length = 12;

    public static bool Matches(string contentType, ReadOnlySpan<byte> start) => contentType switch
    {
        "image/jpeg" => start.StartsWith((ReadOnlySpan<byte>)[0xFF, 0xD8, 0xFF]),
        "image/png" => start.StartsWith((ReadOnlySpan<byte>)[0x89, (byte)'P', (byte)'N', (byte)'G', 0x0D, 0x0A, 0x1A, 0x0A]),
        "image/webp" => start.StartsWith("RIFF"u8) && start.Length >= 12 && start[8..].StartsWith("WEBP"u8),
        "application/pdf" => start.StartsWith("%PDF-"u8),
        "audio/webm" or "video/webm" => start.StartsWith((ReadOnlySpan<byte>)[0x1A, 0x45, 0xDF, 0xA3]),
        "audio/ogg" => start.StartsWith("OggS"u8),
        "audio/mpeg" => start.StartsWith("ID3"u8) || (start.Length >= 2 && start[0] == 0xFF && (start[1] & 0xE0) == 0xE0),
        "audio/mp4" or "video/mp4" => start.Length >= 8 && start[4..].StartsWith("ftyp"u8),
        _ => false,
    };
}
