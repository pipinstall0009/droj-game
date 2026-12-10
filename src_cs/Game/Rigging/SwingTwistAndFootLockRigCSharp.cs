#nullable enable
using System;
using Godot;

namespace Droj.Game.Rigging;

/// <summary>
/// Real-time AAA SkeletonModifier3D rig solver in C#:
/// - Gimbal-lock-free Swing-Twist decomposition & 3-joint forearm/shin twist dispersion
/// - Stance-phase foot locking + pelvis drop + clamped ankle surface-normal tilt
/// - 5-bone Spine/Neck/Head LookAt aim-offset distribution with slew rate limiting
/// </summary>
public partial class SwingTwistAndFootLockRigCSharp : SkeletonModifier3D
{
    [Export] public float MaxPelvisDropMeters { get; set; } = 0.38f;
    [Export] public float FootRayCastHeight { get; set; } = 0.65f;
    [Export] public float FootRayCastDepth { get; set; } = 0.90f;
    [Export] public float MaxAnklePitchDeg { get; set; } = 32.0f;
    [Export] public float MaxAnkleRollDeg { get; set; } = 20.0f;
    [Export] public float MaxAimYawDeg { get; set; } = 82.0f;
    [Export] public float MaxAimPitchDeg { get; set; } = 58.0f;
    [Export] public float AimSlewSpeedDegPerSec { get; set; } = 420.0f;
    [Export] public uint GroundCollisionMask { get; set; } = 1u;

    public AaaHumanoidRigProfileCSharp Profile { get; } = new();
    public Vector3 LookAtWorldTarget { get; set; }
    public bool LookAtEnabled { get; set; }
    public bool LeftFootInStance { get; set; } = true;
    public bool RightFootInStance { get; set; } = true;
    public RigLodTier CurrentLod { get; set; } = RigLodTier.FullAaaRig;

    private float _smoothedPelvisY;
    private float _currentAimYawRad;
    private float _currentAimPitchRad;
    private bool _pelvisInitialized;

    public override void _ProcessModificationWithDelta(double delta)
    {
        var skeleton = GetSkeleton();
        if (skeleton is null || CurrentLod == RigLodTier.FarBakedOnly)
        {
            return;
        }

        float dt = Mathf.Clamp((float)delta, 0.0005f, 0.05f);
        ApplyPelvisAndAnkleAdaptation(skeleton, dt);
        ApplySpineHeadAimOffset(skeleton, dt);

        if (CurrentLod == RigLodTier.FullAaaRig)
        {
            ApplyTwistDispersion(skeleton, Profile.LeftForearmTwist);
            ApplyTwistDispersion(skeleton, Profile.RightForearmTwist);
            ApplyTwistDispersion(skeleton, Profile.LeftShinTwist);
            ApplyTwistDispersion(skeleton, Profile.RightShinTwist);
        }
    }

    public static (Quaternion Swing, Quaternion Twist, float TwistAngleRad) DecomposeSwingTwist(
        Quaternion rotation,
        Vector3 twistAxis)
    {
        Vector3 axis = twistAxis.LengthSquared() > 1e-6f ? twistAxis.Normalized() : Vector3.Up;
        Quaternion q = rotation.Normalized();
        Vector3 r = new(q.X, q.Y, q.Z);
        Vector3 p = axis * r.Dot(axis);

        Quaternion twist = new(p.X, p.Y, p.Z, q.W);
        if (twist.LengthSquared() < 1e-8f)
        {
            twist = Quaternion.Identity;
        }
        else
        {
            twist = twist.Normalized();
        }

        if (twist.W < 0.0f)
        {
            twist = new Quaternion(-twist.X, -twist.Y, -twist.Z, -twist.W);
        }

        Quaternion swing = (q * twist.Inverse()).Normalized();
        float sinHalf = Mathf.Sqrt(Mathf.Clamp(twist.X * twist.X + twist.Y * twist.Y + twist.Z * twist.Z, 0.0f, 1.0f));
        float angle = 2.0f * Mathf.Atan2(sinHalf, Mathf.Clamp(twist.W, -1.0f, 1.0f));
        if (new Vector3(twist.X, twist.Y, twist.Z).Dot(axis) < 0.0f)
        {
            angle = -angle;
        }
        return (swing, twist, angle);
    }

    private void ApplyTwistDispersion(Skeleton3D skeleton, TwistChainSpec spec)
    {
        int distalIdx = skeleton.FindBone(spec.DriverDistalBone);
        if (distalIdx < 0)
        {
            return;
        }

        Quaternion distalRot = skeleton.GetBonePoseRotation(distalIdx);
        var (_, _, twistRad) = DecomposeSwingTwist(distalRot, spec.LocalTwistAxis);
        float maxRad = Mathf.DegToRad(spec.MaxTwistDeg);
        float clampedTwist = Mathf.Clamp(twistRad, -maxRad, maxRad);
        Vector3 axis = spec.LocalTwistAxis.Normalized();

        float prevWeight = 0.0f;
        int count = Mathf.Min(spec.TwistSegments.Length, spec.CumulativeWeights.Length);
        for (int i = 0; i < count; ++i)
        {
            int segIdx = skeleton.FindBone(spec.TwistSegments[i]);
            if (segIdx < 0)
            {
                continue;
            }
            float deltaW = Mathf.Max(0.0f, spec.CumulativeWeights[i] - prevWeight);
            prevWeight = spec.CumulativeWeights[i];
            Quaternion incremental = new(axis, clampedTwist * deltaW);
            Quaternion basePose = skeleton.GetBonePoseRotation(segIdx);
            skeleton.SetBonePoseRotation(segIdx, (basePose * incremental).Normalized());
        }
    }

    private void ApplyPelvisAndAnkleAdaptation(Skeleton3D skeleton, float dt)
    {
        int hipsIdx = skeleton.FindBone(Profile.PelvisBone);
        int lFootIdx = skeleton.FindBone(Profile.LeftFootBone);
        int rFootIdx = skeleton.FindBone(Profile.RightFootBone);
        if (hipsIdx < 0 || lFootIdx < 0 || rFootIdx < 0)
        {
            return;
        }

        var world3d = skeleton.GetWorld3D();
        var space = world3d?.DirectSpaceState;
        if (space is null)
        {
            return;
        }

        Transform3D skelGlobal = skeleton.GlobalTransform;
        Transform3D lFootGlobal = skelGlobal * skeleton.GetBoneGlobalPose(lFootIdx);
        Transform3D rFootGlobal = skelGlobal * skeleton.GetBoneGlobalPose(rFootIdx);

        var (lHit, lY, lNorm) = ProbeGround(space, lFootGlobal.Origin);
        var (rHit, rY, rNorm) = ProbeGround(space, rFootGlobal.Origin);

        float rawDrop = 0.0f;
        if (LeftFootInStance || RightFootInStance)
        {
            float deltaL = (LeftFootInStance && lHit) ? (lY - lFootGlobal.Origin.Y) : 0.0f;
            float deltaR = (RightFootInStance && rHit) ? (rY - rFootGlobal.Origin.Y) : 0.0f;
            rawDrop = Mathf.Clamp(Mathf.Min(deltaL, deltaR), -MaxPelvisDropMeters, 0.12f);
        }

        float alpha = 1.0f - Mathf.Exp(-18.0f * dt);
        if (!_pelvisInitialized)
        {
            _smoothedPelvisY = rawDrop;
            _pelvisInitialized = true;
        }
        else
        {
            _smoothedPelvisY += (rawDrop - _smoothedPelvisY) * alpha;
        }

        Vector3 hipsPos = skeleton.GetBonePosePosition(hipsIdx);
        hipsPos.Y += _smoothedPelvisY * Influence;
        skeleton.SetBonePosePosition(hipsIdx, hipsPos);

        if (lHit && LeftFootInStance)
        {
            ApplyAnkleNormalTilt(skeleton, lFootIdx, lNorm);
        }
        if (rHit && RightFootInStance)
        {
            ApplyAnkleNormalTilt(skeleton, rFootIdx, rNorm);
        }
    }

    private void ApplyAnkleNormalTilt(Skeleton3D skeleton, int footIdx, Vector3 worldNormal)
    {
        Vector3 n = skeleton.GlobalTransform.Basis.Inverse() * worldNormal;
        n = n.Normalized();
        float maxPitch = Mathf.DegToRad(MaxAnklePitchDeg);
        float maxRoll = Mathf.DegToRad(MaxAnkleRollDeg);

        float pitch = Mathf.Clamp(Mathf.Atan2(n.Z, Mathf.Max(0.05f, n.Y)), -maxPitch, maxPitch);
        float roll = Mathf.Clamp(-Mathf.Atan2(n.X, Mathf.Max(0.05f, n.Y)), -maxRoll, maxRoll);
        Quaternion tilt = Quaternion.FromEuler(new Vector3(pitch, 0.0f, roll) * Influence);
        Quaternion pose = skeleton.GetBonePoseRotation(footIdx);
        skeleton.SetBonePoseRotation(footIdx, (pose * tilt).Normalized());
    }

    private void ApplySpineHeadAimOffset(Skeleton3D skeleton, float dt)
    {
        float desiredYaw = 0.0f;
        float desiredPitch = 0.0f;

        if (LookAtEnabled)
        {
            Vector3 localTarget = skeleton.GlobalTransform.AffineInverse() * LookAtWorldTarget;
            desiredYaw = Mathf.Clamp(Mathf.Atan2(-localTarget.X, -localTarget.Z), -Mathf.DegToRad(MaxAimYawDeg), Mathf.DegToRad(MaxAimYawDeg));
            float horiz = Mathf.Max(0.05f, Mathf.Sqrt(localTarget.X * localTarget.X + localTarget.Z * localTarget.Z));
            desiredPitch = Mathf.Clamp(Mathf.Atan2(localTarget.Y - 1.45f, horiz), -Mathf.DegToRad(MaxAimPitchDeg), Mathf.DegToRad(MaxAimPitchDeg));
        }

        float maxDelta = Mathf.DegToRad(AimSlewSpeedDegPerSec) * dt;
        _currentAimYawRad += Mathf.Clamp(desiredYaw - _currentAimYawRad, -maxDelta, maxDelta);
        _currentAimPitchRad += Mathf.Clamp(desiredPitch - _currentAimPitchRad, -maxDelta, maxDelta);

        int count = Profile.SpineAimChain.Length;
        for (int i = 0; i < count; ++i)
        {
            int boneIdx = skeleton.FindBone(Profile.SpineAimChain[i]);
            if (boneIdx < 0)
            {
                continue;
            }
            float yaw = _currentAimYawRad * Profile.SpineYawWeights[i] * Influence;
            float pitch = _currentAimPitchRad * Profile.SpinePitchWeights[i] * Influence;
            Quaternion offset = Quaternion.FromEuler(new Vector3(pitch, yaw, 0.0f));
            Quaternion cur = skeleton.GetBonePoseRotation(boneIdx);
            skeleton.SetBonePoseRotation(boneIdx, Profile.ClampBoneEuler(Profile.SpineAimChain[i], (cur * offset).Normalized()));
        }
    }

    private (bool Hit, float HeightY, Vector3 Normal) ProbeGround(PhysicsDirectSpaceState3D space, Vector3 footPos)
    {
        Vector3 start = footPos + Vector3.Up * FootRayCastHeight;
        Vector3 end = footPos + Vector3.Down * FootRayCastDepth;
        var query = PhysicsRayQueryParameters3D.Create(start, end, GroundCollisionMask);
        var res = space.IntersectRay(query);
        if (res.Count == 0)
        {
            return (false, footPos.Y, Vector3.Up);
        }
        return (true, res["position"].AsVector3().Y, res["normal"].AsVector3().Normalized());
    }
}
