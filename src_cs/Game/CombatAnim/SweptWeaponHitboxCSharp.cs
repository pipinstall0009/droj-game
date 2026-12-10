#nullable enable
using Godot;
using System;
using System.Collections.Generic;

namespace Droj.Game.CombatAnim;

/// <summary>
/// Anti-tunneling swept melee hitbox using sub-stepped physics raycasts between
/// previous and current frame blade base/tip sockets, with per-swing hit deduplication.
/// </summary>
public sealed partial class SweptWeaponHitboxCSharp : Node3D
{
    public readonly record struct HitContact(
        Node3D Target,
        Vector3 ImpactPoint,
        Vector3 ImpactNormal,
        float SweepT,
        bool IsBackstab);

    [Export] public NodePath BladeBaseSocketPath { get; set; } = new();
    [Export] public NodePath BladeTipSocketPath { get; set; } = new();
    [Export] public int SubstepCount { get; set; } = 6;
    [Export] public int SegmentSamples { get; set; } = 3;
    [Export] public uint CollisionMask { get; set; } = 1u << 2;

    private Node3D? _baseSocket;
    private Node3D? _tipSocket;
    private Vector3 _prevBase;
    private Vector3 _prevTip;
    private bool _active;
    private readonly HashSet<ulong> _hitInstanceIds = new(16);

    public event Action<HitContact>? StrikeConnected;

    public override void _Ready()
    {
        _baseSocket = GetNodeOrNull<Node3D>(BladeBaseSocketPath);
        _tipSocket = GetNodeOrNull<Node3D>(BladeTipSocketPath);
    }

    public void BeginSwing()
    {
        _hitInstanceIds.Clear();
        _active = true;
        _prevBase = _baseSocket?.GlobalPosition ?? GlobalPosition;
        _prevTip = _tipSocket?.GlobalPosition ?? (GlobalPosition + Vector3.Forward);
    }

    public void EndSwing()
    {
        _active = false;
    }

    public override void _PhysicsProcess(double delta)
    {
        if (!_active) return;
        StepSweep();
    }

    public int StepSweep()
    {
        Vector3 currBase = _baseSocket?.GlobalPosition ?? GlobalPosition;
        Vector3 currTip = _tipSocket?.GlobalPosition ?? (GlobalPosition + Vector3.Forward);

        World3D? world = GetWorld3D();
        if (world is null)
        {
            _prevBase = currBase;
            _prevTip = currTip;
            return 0;
        }

        PhysicsDirectSpaceState3D space = world.DirectSpaceState;
        int steps = Math.Clamp(SubstepCount, 1, 16);
        int samples = Math.Clamp(SegmentSamples, 2, 6);
        int newHits = 0;

        for (int s = 1; s <= steps; s++)
        {
            float t = s / (float)steps;
            Vector3 b = _prevBase.Lerp(currBase, t);
            Vector3 tip = _prevTip.Lerp(currTip, t);

            for (int k = 0; k < samples; k++)
            {
                float frac = k / (float)(samples - 1);
                Vector3 from = _prevBase.Lerp(_prevTip, frac);
                Vector3 to = b.Lerp(tip, frac);
                if (from.DistanceSquaredTo(to) < 1e-6f) continue;

                var query = PhysicsRayQueryParameters3D.Create(from, to, CollisionMask);
                query.CollideWithAreas = true;
                query.CollideWithBodies = true;
                var hit = space.IntersectRay(query);
                if (hit.Count == 0) continue;

                if (hit["collider"].AsGodotObject() is Node3D target)
                {
                    ulong id = target.GetInstanceId();
                    if (_hitInstanceIds.Contains(id)) continue;

                    _hitInstanceIds.Add(id);
                    Vector3 hitPos = hit["position"].AsVector3();
                    Vector3 hitNormal = hit["normal"].AsVector3();
                    Vector3 targetFwd = -target.GlobalTransform.Basis.Z;
                    Vector3 atkDir = (to - from).Normalized();
                    bool backstab = targetFwd.Dot(atkDir) > 0.45f;

                    StrikeConnected?.Invoke(new HitContact(target, hitPos, hitNormal, t, backstab));
                    newHits++;
                }
            }
        }

        _prevBase = currBase;
        _prevTip = currTip;
        return newHits;
    }
}
