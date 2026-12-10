using System;
using Godot;

namespace Droj.Framework.Animation;

/// <summary>
/// Детерминированный 1D/3D генератор гладкого шума (Cubic Hermite / Gradient Noise)
/// для микро-движений дыхания, дрожи от мороза, естественного покачивания в стойке
/// и органического дрейфа ручной камеры без цикличной синусоидальной искусственности.
/// </summary>
public static class ProceduralPoseNoiseCSharp
{
    public static float Evaluate1D(float x, uint seed = 1337u)
    {
        int i0 = (int)MathF.Floor(x);
        int i1 = i0 + 1;
        float frac = x - i0;
        float u = frac * frac * (3.0f - 2.0f * frac);

        float g0 = HashToSignedUnit(i0, seed);
        float g1 = HashToSignedUnit(i1, seed);
        return Mathf.Lerp(g0 * frac, g1 * (frac - 1.0f), u) * 2.0f;
    }

    public static float EvaluateFbm1D(float x, int octaves = 3, float lacunarity = 2.05f, float gain = 0.5f, uint seed = 1337u)
    {
        float sum = 0.0f;
        float amp = 1.0f;
        float freq = 1.0f;
        float norm = 0.0f;

        int count = Math.Clamp(octaves, 1, 6);
        for (int i = 0; i < count; i++)
        {
            sum += Evaluate1D(x * freq, seed + (uint)(i * 7919)) * amp;
            norm += amp;
            amp *= gain;
            freq *= lacunarity;
        }
        return norm > 1e-6f ? sum / norm : 0.0f;
    }

    public static Vector3 EvaluateMicroSwayVector(float timeSec, float frequencyHz, float amplitude, uint seed = 42u)
    {
        float t = timeSec * Math.Max(0.05f, frequencyHz);
        return new Vector3(
            EvaluateFbm1D(t, 3, 2.1f, 0.5f, seed + 11u),
            EvaluateFbm1D(t, 3, 2.1f, 0.5f, seed + 97u),
            EvaluateFbm1D(t, 3, 2.1f, 0.5f, seed + 251u)
        ) * amplitude;
    }

    public static Vector3 EvaluateFrostShiver(float timeSec, float frostIntensity, uint seed = 9001u)
    {
        float clamped = Mathf.Clamp(frostIntensity, 0.0f, 1.0f);
        if (clamped <= 0.01f) return Vector3.Zero;

        // Высокочастотная нерегулярная дрожь плеч и рук при переохлаждении
        float t = timeSec * Mathf.Lerp(9.0f, 19.0f, clamped);
        float amp = clamped * clamped * 0.032f;
        return new Vector3(
            Evaluate1D(t, seed),
            Evaluate1D(t * 1.13f, seed + 31u) * 0.5f,
            Evaluate1D(t * 0.91f, seed + 67u)
        ) * amp;
    }

    private static float HashToSignedUnit(int n, uint seed)
    {
        uint x = (uint)n ^ seed;
        x = (x ^ 61u) ^ (x >> 16);
        x *= 9u;
        x ^= x >> 4;
        x *= 0x27d4eb2du;
        x ^= x >> 15;
        return ((x & 0xFFFFu) / 32767.5f) - 1.0f;
    }
}
