#nullable enable
using System;
using System.Collections.Generic;
using Godot;

namespace Droj.Game.Rigging;

/// <summary>
/// Runtime pose snapshot & ragdoll-to-animation recovery blender for AAA hit reactions
/// and seamless death/knockdown transitions.
/// </summary>
public partial class HumanoidRetargetAndPoseSnapshotCSharp : Node
{
    private readonly Dictionary<int, Transform3D> _capturedPose = new();
    private float _recoveryBlend;
    private float _recoveryDuration = 0.45f;
    private bool _recovering;

    public bool IsRecovering => _recovering;

    public void CaptureBoneSnapshot(Skeleton3D skeleton)
    {
        _capturedPose.Clear();
        int count = skeleton.GetBoneCount();
        for (int i = 0; i < count; ++i)
        {
            _capturedPose[i] = skeleton.GetBonePose(i);
        }
    }

    public void BeginRagdollRecoveryBlend(Skeleton3D skeleton, float durationSec = 0.45f)
    {
        CaptureBoneSnapshot(skeleton);
        _recoveryDuration = Mathf.Max(0.05f, durationSec);
        _recoveryBlend = 1.0f;
        _recovering = true;
    }

    public void StepRecoveryBlend(Skeleton3D skeleton, float dt)
    {
        if (!_recovering)
        {
            return;
        }

        _recoveryBlend = Mathf.Max(0.0f, _recoveryBlend - Mathf.Clamp(dt, 0.0f, 0.05f) / _recoveryDuration);
        float w = _recoveryBlend * _recoveryBlend;

        foreach (var kvp in _capturedPose)
        {
            int idx = kvp.Key;
            if (idx < 0 || idx >= skeleton.GetBoneCount())
            {
                continue;
            }
            Transform3D animPose = skeleton.GetBonePose(idx);
            Transform3D blended = animPose.InterpolateWith(kvp.Value, w);
            skeleton.SetBonePose(idx, blended);
        }

        if (_recoveryBlend <= 0.001f)
        {
            _recovering = false;
            _capturedPose.Clear();
        }
    }
}
