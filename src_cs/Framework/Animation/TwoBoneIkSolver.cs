using System;
using Godot;

namespace Droj.Framework.Animation;

/// <summary>
/// Аналитический решатель двухкостной обратной кинематики (Two-Bone IK) по теореме косинусов
/// с выравниванием плоскости сгиба через Pole-вектор и мягким ограничением выпрямления (soft-extension).
/// </summary>
public static class TwoBoneIkSolver
{
    public readonly struct TwoBoneResult
    {
        public readonly Vector3 RootPos;
        public readonly Vector3 MidPos;
        public readonly Vector3 EndPos;
        public readonly Quaternion UpperRotation;
        public readonly Quaternion LowerRotation;

        public TwoBoneResult(
            Vector3 rootPos,
            Vector3 midPos,
            Vector3 endPos,
            Quaternion upperRotation,
            Quaternion lowerRotation)
        {
            RootPos = rootPos;
            MidPos = midPos;
            EndPos = endPos;
            UpperRotation = upperRotation;
            LowerRotation = lowerRotation;
        }
    }

    public static TwoBoneResult Solve(
        Vector3 rootPos,
        float upperLen,
        float lowerLen,
        Vector3 targetPos,
        Vector3 polePos,
        float softMargin = 0.02f)
    {
        float l1 = MathF.Max(upperLen, 0.01f);
        float l2 = MathF.Max(lowerLen, 0.01f);
        float maxReach = MathF.Max((l1 + l2) - MathF.Max(softMargin, 0.0f), 0.02f);
        float minReach = MathF.Abs(l1 - l2) + 0.02f;

        Vector3 toTarget = targetPos - rootPos;
        float rawDist = toTarget.Length();
        Vector3 dir = rawDist > 0.0001f ? toTarget / rawDist : Vector3.Down;
        float dist = Math.Clamp(rawDist, minReach, maxReach);

        Vector3 clampedEnd = rootPos + dir * dist;

        // Вычисляем угол сгиба в корневом суставе по теореме косинусов
        float cosAngle0 = Math.Clamp((l1 * l1 + dist * dist - l2 * l2) / (2.0f * l1 * dist), -1.0f, 1.0f);
        float sinAngle0 = MathF.Sqrt(MathF.Max(0.0f, 1.0f - cosAngle0 * cosAngle0));

        // Строим ортонормированный базис плоскости сгиба по Pole-вектору
        Vector3 poleVec = polePos - rootPos;
        Vector3 projPole = poleVec - dir * poleVec.Dot(dir);
        if (projPole.LengthSquared() < 0.00001f)
        {
            projPole = dir.Cross(Vector3.Right);
            if (projPole.LengthSquared() < 0.00001f)
            {
                projPole = dir.Cross(Vector3.Forward);
            }
        }
        Vector3 bendNormal = projPole.Normalized();

        Vector3 midPos = rootPos + (dir * cosAngle0 + bendNormal * sinAngle0) * l1;
        Vector3 upperDir = (midPos - rootPos).Normalized();
        Vector3 lowerDir = (clampedEnd - midPos).Normalized();

        Vector3 planeNormal = upperDir.Cross(bendNormal).Normalized();
        if (planeNormal.LengthSquared() < 0.0001f)
        {
            planeNormal = Vector3.Right;
        }

        var upperBasis = new Basis(planeNormal, upperDir, planeNormal.Cross(upperDir).Normalized()).Orthonormalized();
        var lowerBasis = new Basis(planeNormal, lowerDir, planeNormal.Cross(lowerDir).Normalized()).Orthonormalized();

        return new TwoBoneResult(
            rootPos,
            midPos,
            clampedEnd,
            upperBasis.GetRotationQuaternion(),
            lowerBasis.GetRotationQuaternion());
    }
}
