using System;
using Godot;

namespace Droj.Framework.Animation;

/// <summary>
/// Граф смешивания скелетных поз (Pose Blending Graph) на структурах без аллокаций:
/// линейное смешивание Blend1D, масочное наложение верхней части тела и аддитивные слои отдачи.
/// </summary>
public sealed class AnimationBlendGraphCSharp
{
    public struct BonePose
    {
        public Vector3 Position;
        public Quaternion Rotation;
        public Vector3 Scale;

        public static BonePose Identity => new()
        {
            Position = Vector3.Zero,
            Rotation = Quaternion.Identity,
            Scale = Vector3.One,
        };
    }

    public static void BlendPoses(
        ReadOnlySpan<BonePose> poseA,
        ReadOnlySpan<BonePose> poseB,
        float weightB,
        Span<BonePose> output)
    {
        int count = Math.Min(output.Length, Math.Min(poseA.Length, poseB.Length));
        float w = Math.Clamp(weightB, 0.0f, 1.0f);

        for (int i = 0; i < count; i++)
        {
            output[i] = new BonePose
            {
                Position = poseA[i].Position.Lerp(poseB[i].Position, w),
                Rotation = poseA[i].Rotation.Normalized().Slerp(poseB[i].Rotation.Normalized(), w),
                Scale = poseA[i].Scale.Lerp(poseB[i].Scale, w),
            };
        }
    }

    public static void ApplyMaskedLayer(
        Span<BonePose> basePose,
        ReadOnlySpan<BonePose> overlayPose,
        ReadOnlySpan<float> boneMaskWeights,
        float globalAlpha)
    {
        int count = Math.Min(basePose.Length, Math.Min(overlayPose.Length, boneMaskWeights.Length));
        float alpha = Math.Clamp(globalAlpha, 0.0f, 1.0f);

        for (int i = 0; i < count; i++)
        {
            float w = Math.Clamp(boneMaskWeights[i] * alpha, 0.0f, 1.0f);
            if (w <= 0.001f) continue;

            basePose[i] = new BonePose
            {
                Position = basePose[i].Position.Lerp(overlayPose[i].Position, w),
                Rotation = basePose[i].Rotation.Normalized().Slerp(overlayPose[i].Rotation.Normalized(), w),
                Scale = basePose[i].Scale.Lerp(overlayPose[i].Scale, w),
            };
        }
    }

    public static void ApplyAdditiveOffset(
        Span<BonePose> basePose,
        ReadOnlySpan<BonePose> additiveOffsets,
        float weight)
    {
        int count = Math.Min(basePose.Length, additiveOffsets.Length);
        float w = Math.Clamp(weight, 0.0f, 1.0f);
        if (w <= 0.001f) return;

        for (int i = 0; i < count; i++)
        {
            Quaternion addRot = Quaternion.Identity.Slerp(additiveOffsets[i].Rotation.Normalized(), w);
            basePose[i] = new BonePose
            {
                Position = basePose[i].Position + additiveOffsets[i].Position * w,
                Rotation = (basePose[i].Rotation * addRot).Normalized(),
                Scale = basePose[i].Scale,
            };
        }
    }
}
