using System.Buffers.Binary;
using System.Security.Cryptography;

namespace Nabd.Domain.Common;

/// <summary>
/// COMB identifiers that SQL Server sorts in creation order, so clustered indexes grow at the end.
/// SQL Server compares the last six bytes first, then bytes 8 and 9: these hold the time in milliseconds
/// and a counter for ids made in the same millisecond. The other 64 bits are random.
/// </summary>
public static class SequentialGuid
{
    private static readonly object Gate = new();
    private static long _lastMs;
    private static ushort _counter;

    public static Guid NewGuid() => NewGuid(DateTimeOffset.UtcNow);

    public static Guid NewGuid(DateTimeOffset now)
    {
        long ms;
        ushort counter;
        lock (Gate)
        {
            ms = now.ToUnixTimeMilliseconds();
            if (ms > _lastMs)
            {
                _lastMs = ms;
                _counter = 0;
            }
            else if (_counter == ushort.MaxValue)
            {
                _lastMs++;
                _counter = 0;
            }
            else
            {
                _counter++;
            }

            // If the clock moved back, keep the later time so that order is never lost.
            ms = _lastMs;
            counter = _counter;
        }

        Span<byte> bytes = stackalloc byte[16];
        RandomNumberGenerator.Fill(bytes[..8]);
        BinaryPrimitives.WriteUInt16BigEndian(bytes[8..], counter);
        BinaryPrimitives.WriteUInt16BigEndian(bytes[10..], (ushort)(ms >> 32));
        BinaryPrimitives.WriteUInt32BigEndian(bytes[12..], (uint)ms);
        return new Guid(bytes);
    }
}
