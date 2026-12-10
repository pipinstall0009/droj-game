using System;
using Godot;

namespace Droj.Framework.Animation;

/// <summary>
/// Решатель обратной кинематики CCD (Cyclic Coordinate Descent) с угловыми ограничениями суставов
/// для механических манипуляторов, позвоночника и щупалец.
/// </summary>
public static class CcdIkSolver
{
    public static int SolveInPlace(
        Span<Vector3> worldPositions,
        ReadOnlySpan<float> boneLengths,
        Vector3 targetPos,
        float maxJointAngleRad = 0.85f,
        int maxIterations = 10,
        float tolerance = 0.008f)
    {
        int count = worldPositions.Length;
        if (count < 2 || boneLengths.Length < count - 1) return 0;

        float tolSq = tolerance * tolerance;
        int iter = 0;

        for (; iter < maxIterations; iter++)
        {
            if (worldPositions[count - 1].DistanceSquaredTo(targetPos) <= tolSq)
            {
                break;
            }

            // Проход от предпоследнего сустава к корню
            for (int i = count - 2; i >= 0; i--)
            {
                Vector3 pivot = worldPositions[i];
                Vector3 toEnd = worldPositions[count - 1] - pivot;
                Vector3 toTarget = targetPos - pivot;

                if (toEnd.LengthSquared() < 0.00001f || toTarget.LengthSquared() < 0.00001f)
                {
                    continue;
                }

                Vector3 dirEnd = toEnd.Normalized();
                Vector3 dirTarget = toTarget.Normalized();
                float dot = Math.Clamp(dirEnd.Dot(dirTarget), -1.0f, 1.0f);
                float angle = MathF.Acos(dot);

                if (angle < 0.001f) continue;

                angle = MathF.Min(angle, maxJointAngleRad);
                Vector3 axis = dirEnd.Cross(dirTarget);
                if (axis.LengthSquared() < 0.00001f) continue;

                var rot = new Quaternion(axis.Normalized(), angle);
                for (int j = i + 1; j < count; j++)
                {
                    Vector3 offset = worldPositions[j] - pivot;
                    worldPositions[j] = pivot + rot * offset;
                }
            }

            // Восстановление точных длин костей для исключения дрейфа
            for (int i = 0; i < count - 1; i++)
            {
                Vector3 seg = worldPositions[i + 1] - worldPositions[i];
                float len = seg.Length();
                Vector3 dir = len > 0.0001f ? seg / len : Vector3.Forward;
                worldPositions[i + 1] = worldPositions[i] + dir * boneLengths[i];
            }
        }

        return iter;
    }
}
