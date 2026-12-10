using System;
using Godot;

namespace Droj.Framework.Animation;

/// <summary>
/// Многосуставный решатель обратной кинематики FABRIK (Forward And Backward Reaching IK)
/// для хвостов, плащей, цепей и шарнирных конечностей без аллокаций в куче (Span<Vector3>).
/// </summary>
public static class FabrikChainSolver
{
    public static int SolveInPlace(
        Span<Vector3> joints,
        ReadOnlySpan<float> boneLengths,
        Vector3 targetPos,
        Vector3 poleHint,
        int maxIterations = 8,
        float tolerance = 0.005f)
    {
        int count = joints.Length;
        if (count < 2 || boneLengths.Length < count - 1) return 0;

        Vector3 rootOrigin = joints[0];
        float totalLength = 0.0f;
        for (int i = 0; i < count - 1; i++)
        {
            totalLength += MathF.Max(boneLengths[i], 0.001f);
        }

        // Если цель вне досягаемости — вытягиваем цепь в линию к цели
        Vector3 rootToTarget = targetPos - rootOrigin;
        float targetDist = rootToTarget.Length();
        if (targetDist >= totalLength)
        {
            Vector3 dir = targetDist > 0.0001f ? rootToTarget / targetDist : Vector3.Forward;
            for (int i = 0; i < count - 1; i++)
            {
                joints[i + 1] = joints[i] + dir * boneLengths[i];
            }
            return 1;
        }

        float tolSq = tolerance * tolerance;
        int iter = 0;
        for (; iter < maxIterations; iter++)
        {
            if (joints[count - 1].DistanceSquaredTo(targetPos) <= tolSq)
            {
                break;
            }

            // Прямой проход (от конца к корню)
            joints[count - 1] = targetPos;
            for (int i = count - 2; i >= 0; i--)
            {
                Vector3 seg = joints[i] - joints[i + 1];
                float len = seg.Length();
                Vector3 dir = len > 0.0001f ? seg / len : Vector3.Up;
                joints[i] = joints[i + 1] + dir * boneLengths[i];
            }

            // Обратный проход (от корня к концу)
            joints[0] = rootOrigin;
            for (int i = 0; i < count - 1; i++)
            {
                Vector3 seg = joints[i + 1] - joints[i];
                float len = seg.Length();
                Vector3 dir = len > 0.0001f ? seg / len : Vector3.Down;
                joints[i + 1] = joints[i] + dir * boneLengths[i];
            }
        }

        // Лёгкое смещение промежуточных суставов к Pole-направлению для стабильного сгиба
        if (count >= 3 && poleHint.LengthSquared() > 0.0001f)
        {
            Vector3 poleNorm = poleHint.Normalized();
            for (int i = 1; i < count - 1; i++)
            {
                Vector3 lineDir = (joints[count - 1] - rootOrigin).Normalized();
                Vector3 offset = poleNorm - lineDir * poleNorm.Dot(lineDir);
                if (offset.LengthSquared() > 0.0001f)
                {
                    joints[i] += offset.Normalized() * 0.01f;
                }
            }
        }

        return iter;
    }
}
