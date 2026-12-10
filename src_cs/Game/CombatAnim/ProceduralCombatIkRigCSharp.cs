#nullable enable
using Godot;
using System;

namespace Droj.Game.CombatAnim;

/// <summary>
/// Procedural combat IK & spring-damper flinch rig:
/// Analytic Two-Bone IK with pole target, weapon recoil spring, and SkeletonModifier3D integration.
/// </summary>
public sealed partial class ProceduralCombatIkRigCSharp : Node3D
{
    [Export] public NodePath SkeletonPath { get; set; } = new();
    [Export] public float UpperLimbLen { get; set; } = 0.34f;
    [Export] public float LowerLimbLen { get; set; } = 0.34f;

    private Skeleton3D? _skeleton;
    private Vector3 _recoilPos;
    private Vector3 _recoilVel;

    public Vector3 CurrentRecoilOffset => _recoilPos;

    public override void _Ready()
    {
        _skeleton = GetNodeOrNull<Skeleton3D>(SkeletonPath);
    }

    public override void _Process(double delta)
    {
        float dt = Math.Clamp((float)delta, 0.0f, 0.05f);
        const float stiffness = 180.0f;
        const float damping = 16.0f;

        Vector3 accel = -stiffness * _recoilPos - damping * _recoilVel;
        _recoilVel += accel * dt;
        _recoilPos += _recoilVel * dt;
    }

    public void AddRecoilImpulse(Vector3 impulse)
    {
        _recoilVel += impulse;
    }

    public (Vector3 MidJoint, Vector3 EndEffector, bool Reached) SolveTwoBoneAnalytic(
        Vector3 root, Vector3 target, Vector3 pole)
    {
        float l1 = Math.Max(0.05f, UpperLimbLen);
        float l2 = Math.Max(0.05f, LowerLimbLen);
        Vector3 toTarget = target - root;
        float rawDist = toTarget.Length();
        float maxReach = (l1 + l2) * 0.995f;
        float minReach = Math.Abs(l1 - l2) + 0.02f;
        float dist = Math.Clamp(rawDist, minReach, maxReach);

        Vector3 dir = rawDist > 1e-5f ? toTarget / rawDist : Vector3.Forward;
        Vector3 endEffector = root + dir * dist;

        float cosAngle = Math.Clamp((l1 * l1 + dist * dist - l2 * l2) / (2.0f * l1 * dist), -1.0f, 1.0f);
        float sinAngle = MathF.Sqrt(Math.Max(0.0f, 1.0f - cosAngle * cosAngle));

        Vector3 toPole = pole - root;
        Vector3 orthoPole = toPole - dir * toPole.Dot(dir);
        if (orthoPole.LengthSquared() < 1e-6f)
        {
            orthoPole = dir.Cross(Vector3.Right);
            if (orthoPole.LengthSquared() < 1e-6f) orthoPole = dir.Cross(Vector3.Forward);
        }
        Vector3 bendAxis = orthoPole.Normalized();
        Vector3 midJoint = root + dir * (l1 * cosAngle) + bendAxis * (l1 * sinAngle);
        return (midJoint, endEffector, rawDist <= maxReach);
    }
}
