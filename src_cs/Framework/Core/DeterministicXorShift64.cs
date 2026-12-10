using System;
using System.Runtime.CompilerServices;

namespace Droj.Framework.Core;

/// <summary>
/// Детерминированный высокоскоростной генератор псевдослучайных чисел (Xorshift64*)
/// для воспроизводимой симуляции боя, генерации подземелий и AI.
/// </summary>
public struct DeterministicXorShift64
{
    private ulong _state;

    public DeterministicXorShift64(ulong seed)
    {
        _state = seed == 0 ? 0x9E3779B97F4A7C15UL : seed;
    }

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public ulong NextUInt64()
    {
        ulong x = _state;
        x ^= x >> 12;
        x ^= x << 25;
        x ^= x >> 27;
        _state = x;
        return x * 0x2545F4914F6CDD1DUL;
    }

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public float NextFloat01()
    {
        return (NextUInt64() >> 40) * (1.0f / 16777216.0f);
    }

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public int NextRange(int minInclusive, int maxExclusive)
    {
        if (maxExclusive <= minInclusive) return minInclusive;
        ulong span = (ulong)(maxExclusive - minInclusive);
        return minInclusive + (int)(NextUInt64() % span);
    }

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public float NextRangeFloat(float min, float max)
    {
        return min + (max - min) * NextFloat01();
    }
}
