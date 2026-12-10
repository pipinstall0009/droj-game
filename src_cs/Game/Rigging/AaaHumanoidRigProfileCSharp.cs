#nullable enable
using System;
using System.Collections.Generic;
using Godot;

namespace Droj.Game.Rigging;

public enum RigLodTier : byte
{
    FullAaaRig = 0,     // <= 20m: FootIK + HandIK + 3-joint Twist + SpineAim + SpringBones
    MidCombatRig = 1,   // 20m..45m: FootIK + SpineAim only
    FarBakedOnly = 2    // > 45m: Baked AnimationMixer only (zero modifier overhead)
}

public readonly record struct BoneRomLimit(
    string BoneName,
    Vector3 MinEulerDeg,
    Vector3 MaxEulerDeg,
    float Stiffness);

public readonly record struct TwistChainSpec(
    string DriverDistalBone,
    string[] TwistSegments,
    float[] CumulativeWeights,
    Vector3 LocalTwistAxis,
    float MaxTwistDeg);

/// <summary>
/// AAA Humanoid Rig Profile defining canonical bone chains, 3-joint twist dispersion specs,
/// anatomical ROM clamps, pole vector offsets, and distance-based Rig LOD tiers.
/// </summary>
public sealed class AaaHumanoidRigProfileCSharp
{
    public string PelvisBone { get; init; } = "Hips";
    public string[] SpineAimChain { get; init; } = { "Spine", "Spine1", "Chest", "Neck", "Head" };
    public float[] SpineYawWeights { get; init; } = { 0.12f, 0.16f, 0.22f, 0.20f, 0.30f };
    public float[] SpinePitchWeights { get; init; } = { 0.10f, 0.15f, 0.20f, 0.22f, 0.33f };

    public string LeftThighBone { get; init; } = "LeftUpperLeg";
    public string LeftShinBone { get; init; } = "LeftLowerLeg";
    public string LeftFootBone { get; init; } = "LeftFoot";
    public string RightThighBone { get; init; } = "RightUpperLeg";
    public string RightShinBone { get; init; } = "RightLowerLeg";
    public string RightFootBone { get; init; } = "RightFoot";

    public string LeftUpperArmBone { get; init; } = "LeftUpperArm";
    public string LeftForearmBone { get; init; } = "LeftLowerArm";
    public string LeftHandBone { get; init; } = "LeftHand";
    public string RightUpperArmBone { get; init; } = "RightUpperArm";
    public string RightForearmBone { get; init; } = "RightLowerArm";
    public string RightHandBone { get; init; } = "RightHand";

    public TwistChainSpec LeftForearmTwist { get; init; } = new(
        "LeftHand",
        new[] { "LeftForearmTwist_01", "LeftForearmTwist_02", "LeftForearmTwist_03" },
        new[] { 0.333f, 0.667f, 1.0f },
        Vector3.Up,
        150.0f);

    public TwistChainSpec RightForearmTwist { get; init; } = new(
        "RightHand",
        new[] { "RightForearmTwist_01", "RightForearmTwist_02", "RightForearmTwist_03" },
        new[] { 0.333f, 0.667f, 1.0f },
        Vector3.Up,
        150.0f);

    public TwistChainSpec LeftShinTwist { get; init; } = new(
        "LeftFoot",
        new[] { "LeftShinTwist_01", "LeftShinTwist_02", "LeftShinTwist_03" },
        new[] { 0.30f, 0.65f, 1.0f },
        Vector3.Up,
        75.0f);

    public TwistChainSpec RightShinTwist { get; init; } = new(
        "RightFoot",
        new[] { "RightShinTwist_01", "RightShinTwist_02", "RightShinTwist_03" },
        new[] { 0.30f, 0.65f, 1.0f },
        Vector3.Up,
        75.0f);

    public Dictionary<string, BoneRomLimit> AnatomicalLimits { get; } = new(StringComparer.Ordinal)
    {
        ["LeftLowerLeg"] = new("LeftLowerLeg", new Vector3(0.0f, -5.0f, -5.0f), new Vector3(145.0f, 5.0f, 5.0f), 0.95f),
        ["RightLowerLeg"] = new("RightLowerLeg", new Vector3(0.0f, -5.0f, -5.0f), new Vector3(145.0f, 5.0f, 5.0f), 0.95f),
        ["LeftFoot"] = new("LeftFoot", new Vector3(-35.0f, -20.0f, -22.0f), new Vector3(45.0f, 20.0f, 22.0f), 0.85f),
        ["RightFoot"] = new("RightFoot", new Vector3(-35.0f, -20.0f, -22.0f), new Vector3(45.0f, 20.0f, 22.0f), 0.85f),
        ["Head"] = new("Head", new Vector3(-42.0f, -68.0f, -25.0f), new Vector3(38.0f, 68.0f, 25.0f), 0.80f),
        ["Neck"] = new("Neck", new Vector3(-25.0f, -40.0f, -18.0f), new Vector3(25.0f, 40.0f, 18.0f), 0.85f)
    };

    public static RigLodTier SelectLodTier(float cameraDistanceMeters, bool isBossOrPlayer)
    {
        if (isBossOrPlayer || cameraDistanceMeters <= 20.0f)
        {
            return RigLodTier.FullAaaRig;
        }
        return cameraDistanceMeters <= 45.0f ? RigLodTier.MidCombatRig : RigLodTier.FarBakedOnly;
    }

    public Quaternion ClampBoneEuler(string boneName, Quaternion localRot)
    {
        if (!AnatomicalLimits.TryGetValue(boneName, out var limit))
        {
            return localRot;
        }
        Vector3 euler = localRot.GetEuler();
        Vector3 minRad = new(
            Mathf.DegToRad(limit.MinEulerDeg.X),
            Mathf.DegToRad(limit.MinEulerDeg.Y),
            Mathf.DegToRad(limit.MinEulerDeg.Z));
        Vector3 maxRad = new(
            Mathf.DegToRad(limit.MaxEulerDeg.X),
            Mathf.DegToRad(limit.MaxEulerDeg.Y),
            Mathf.DegToRad(limit.MaxEulerDeg.Z));

        Vector3 clamped = new(
            Mathf.Clamp(euler.X, minRad.X, maxRad.X),
            Mathf.Clamp(euler.Y, minRad.Y, maxRad.Y),
            Mathf.Clamp(euler.Z, minRad.Z, maxRad.Z));
        return Quaternion.FromEuler(clamped).Normalized();
    }
}
