#nullable enable
using Godot;
using System;

namespace Droj.Game.VisualAudio;

/// <summary>
/// Computes Woodworth spherical-head ITD (Interaural Time Difference), ILD, and head-shadow
/// lowpass parameters for 3D spatialized sound sources.
/// </summary>
public sealed class BinauralSpatialAudioCSharp
{
    public const float SpeedOfSoundColdMs = 324.0f;

    public readonly record struct BinauralResult(
        float LeftGain,
        float RightGain,
        float LeftDelayMs,
        float RightDelayMs,
        float LeftShadowHz,
        float RightShadowHz);

    public static BinauralResult Evaluate(Vector3 listenerPos, Basis listenerBasis, Vector3 sourcePos, float headRadiusM = 0.0875f)
    {
        Vector3 toSource = sourcePos - listenerPos;
        float dist = toSource.Length();
        if (dist < 0.001f)
        {
            return new BinauralResult(1.0f, 1.0f, 0.0f, 0.0f, 18500.0f, 18500.0f);
        }

        Vector3 dir = toSource / dist;
        Vector3 forward = -listenerBasis.Z;
        Vector3 right = listenerBasis.X;
        float x = dir.Dot(right);
        float z = dir.Dot(forward);
        float azimuth = MathF.Atan2(x, z);

        float sinAz = MathF.Sin(azimuth);
        float absAz = MathF.Abs(azimuth);
        float itdMs = (headRadiusM / SpeedOfSoundColdMs) * (MathF.Abs(sinAz) + MathF.Min(MathF.PI * 0.5f, absAz)) * 1000.0f;
        float distAtten = 1.0f / (1.0f + dist * 0.14f);
        float ildBias = MathF.Abs(sinAz) * 0.42f;

        if (sinAz >= 0.0f)
        {
            return new BinauralResult(
                distAtten * (1.0f - ildBias),
                distAtten,
                itdMs,
                0.0f,
                Math.Clamp(18500.0f - MathF.Abs(sinAz) * 12500.0f, 3200.0f, 18500.0f),
                18500.0f);
        }

        return new BinauralResult(
            distAtten,
            distAtten * (1.0f - ildBias),
            0.0f,
            itdMs,
            18500.0f,
            Math.Clamp(18500.0f - MathF.Abs(sinAz) * 12500.0f, 3200.0f, 18500.0f));
    }
}
