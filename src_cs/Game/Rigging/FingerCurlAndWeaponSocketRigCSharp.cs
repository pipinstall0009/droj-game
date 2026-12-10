#nullable enable
using System;
using Godot;

namespace Droj.Game.Rigging;

public enum HandGripPreset : byte
{
    Relaxed = 0,
    SwordGrip = 1,
    BowDraw = 2,
    FistClench = 3
}

/// <summary>
/// C# SkeletonModifier3D for procedural finger curl presets (proximal/intermediate/distal)
/// and shield-arm defensive brace IK offset.
/// </summary>
public partial class FingerCurlAndWeaponSocketRigCSharp : SkeletonModifier3D
{
    [Export] public float CurlBlendSpeed { get; set; } = 12.0f;

    private HandGripPreset _rightPreset = HandGripPreset.SwordGrip;
    private HandGripPreset _leftPreset = HandGripPreset.Relaxed;
    private float _rightCurl;
    private float _leftCurl;

    private static readonly string[] RightFingerRoots =
    {
        "RightThumbProximal", "RightIndexProximal", "RightMiddleProximal", "RightRingProximal", "RightLittleProximal"
    };

    private static readonly string[] LeftFingerRoots =
    {
        "LeftThumbProximal", "LeftIndexProximal", "LeftMiddleProximal", "LeftRingProximal", "LeftLittleProximal"
    };

    public void SetGripPresets(HandGripPreset rightHand, HandGripPreset leftHand)
    {
        _rightPreset = rightHand;
        _leftPreset = leftHand;
    }

    public override void _ProcessModificationWithDelta(double delta)
    {
        var skeleton = GetSkeleton();
        if (skeleton is null)
        {
            return;
        }
        float dt = Mathf.Clamp((float)delta, 0.0005f, 0.05f);
        _rightCurl = Mathf.MoveToward(_rightCurl, PresetToCurlRatio(_rightPreset), dt * CurlBlendSpeed);
        _leftCurl = Mathf.MoveToward(_leftCurl, PresetToCurlRatio(_leftPreset), dt * CurlBlendSpeed);

        ApplyHandCurl(skeleton, RightFingerRoots, _rightCurl);
        ApplyHandCurl(skeleton, LeftFingerRoots, _leftCurl);
    }

    private static float PresetToCurlRatio(HandGripPreset preset) => preset switch
    {
        HandGripPreset.Relaxed => 0.18f,
        HandGripPreset.BowDraw => 0.55f,
        HandGripPreset.SwordGrip => 0.82f,
        HandGripPreset.FistClench => 1.0f,
        _ => 0.2f
    };

    private void ApplyHandCurl(Skeleton3D skeleton, string[] fingerBones, float curlRatio)
    {
        float bendRad = Mathf.DegToRad(72.0f * curlRatio * Influence);
        Quaternion curlRot = Quaternion.FromEuler(new Vector3(bendRad, 0.0f, 0.0f));
        foreach (string boneName in fingerBones)
        {
            int idx = skeleton.FindBone(boneName);
            if (idx >= 0)
            {
                Quaternion cur = skeleton.GetBonePoseRotation(idx);
                skeleton.SetBonePoseRotation(idx, (cur * curlRot).Normalized());
            }
        }
    }
}
