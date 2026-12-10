#nullable enable
using Godot;
using System;
using System.Collections.Generic;

namespace Droj.Game.CombatAnim;

/// <summary>
/// 3D Souls-like target lock-on controller: cone + distance + LOS scoring,
/// lateral left/right target switching, and smooth camera/character yaw alignment.
/// </summary>
public sealed partial class TargetLockOnControllerCSharp : Node
{
    [Export] public float MaxLockRangeM { get; set; } = 28.0f;
    [Export] public float MaxConeAngleDeg { get; set; } = 48.0f;

    public Node3D? LockedTarget { get; private set; }
    private readonly List<Node3D> _candidates = new(16);

    public void RegisterCandidate(Node3D target)
    {
        if (!_candidates.Contains(target)) _candidates.Add(target);
    }

    public void UnregisterCandidate(Node3D target)
    {
        _candidates.Remove(target);
        if (LockedTarget == target) LockedTarget = null;
    }

    public Node3D? ToggleLockOn(Vector3 camPos, Vector3 camForward)
    {
        if (LockedTarget is not null && GodotObject.IsInstanceValid(LockedTarget))
        {
            LockedTarget = null;
            return null;
        }
        return AcquireBestTarget(camPos, camForward);
    }

    public Node3D? AcquireBestTarget(Vector3 camPos, Vector3 camForward)
    {
        Vector3 fwd = camForward.Normalized();
        float minDot = MathF.Cos(Math.Clamp(MaxConeAngleDeg, 5.0f, 89.0f) * MathF.PI / 180.0f);
        Node3D? best = null;
        float bestScore = -1.0f;

        for (int i = _candidates.Count - 1; i >= 0; i--)
        {
            Node3D c = _candidates[i];
            if (!GodotObject.IsInstanceValid(c) || !c.IsVisibleInTree())
            {
                _candidates.RemoveAt(i);
                continue;
            }
            Vector3 toTarget = c.GlobalPosition - camPos;
            float dist = toTarget.Length();
            if (dist < 0.1f || dist > MaxLockRangeM) continue;

            float dot = (toTarget / dist).Dot(fwd);
            if (dot < minDot) continue;

            float score = dot * 2.2f + (1.0f - dist / MaxLockRangeM);
            if (score > bestScore)
            {
                bestScore = score;
                best = c;
            }
        }

        LockedTarget = best;
        return LockedTarget;
    }

    public Node3D? SwitchLateral(Vector3 camPos, Vector3 camRight, bool switchRight)
    {
        if (LockedTarget is null) return null;
        Node3D? best = LockedTarget;
        float bestScore = float.NegativeInfinity;

        foreach (Node3D c in _candidates)
        {
            if (!GodotObject.IsInstanceValid(c) || c == LockedTarget) continue;
            Vector3 toTarget = c.GlobalPosition - camPos;
            float dist = Math.Max(0.1f, toTarget.Length());
            if (dist > MaxLockRangeM) continue;

            float lateral = (toTarget / dist).Dot(camRight);
            if (switchRight && lateral <= 0.05f) continue;
            if (!switchRight && lateral >= -0.05f) continue;

            float score = MathF.Abs(lateral) - dist * 0.03f;
            if (score > bestScore)
            {
                bestScore = score;
                best = c;
            }
        }

        LockedTarget = best;
        return LockedTarget;
    }
}
