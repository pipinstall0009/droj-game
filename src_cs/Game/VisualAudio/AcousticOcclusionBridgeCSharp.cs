#nullable enable
using Godot;
using System;

namespace Droj.Game.VisualAudio;

/// <summary>
/// Performs 3D physics raycast probing around the listener to estimate indoor enclosure,
/// Sabine RT60 reverberation, and direct source-to-listener wall occlusion.
/// </summary>
public sealed partial class AcousticOcclusionBridgeCSharp : Node3D
{
    [Export] public NodePath BusDirectorPath { get; set; } = new();
    [Export] public float ProbeIntervalSec { get; set; } = 0.15f;
    [Export] public float MaxProbeDistanceM { get; set; } = 22.0f;

    private DynamicAudioBusDirectorCSharp? _busDirector;
    private float _probeTimer;
    private float _lastEnclosure01;
    private float _lastRt60Sec = 0.35f;

    private static readonly Vector3[] EnclosureDirs =
    {
        Vector3.Up,
        Vector3.Forward,
        Vector3.Back,
        Vector3.Left,
        Vector3.Right,
        new Vector3(1, 1, 1).Normalized(),
        new Vector3(-1, 1, 1).Normalized(),
        new Vector3(1, 1, -1).Normalized(),
        new Vector3(-1, 1, -1).Normalized()
    };

    public float LastEnclosure01 => _lastEnclosure01;
    public float LastRt60Sec => _lastRt60Sec;

    public override void _Ready()
    {
        _busDirector = GetNodeOrNull<DynamicAudioBusDirectorCSharp>(BusDirectorPath);
    }

    public override void _PhysicsProcess(double delta)
    {
        _probeTimer += (float)delta;
        if (_probeTimer < ProbeIntervalSec)
        {
            return;
        }
        _probeTimer = 0.0f;
        ProbeEnclosure(GlobalPosition);
    }

    public void ProbeEnclosure(Vector3 listenerPos)
    {
        World3D? world = GetWorld3D();
        if (world is null)
        {
            return;
        }
        PhysicsDirectSpaceState3D space = world.DirectSpaceState;

        int hits = 0;
        float distSum = 0.0f;
        foreach (Vector3 dir in EnclosureDirs)
        {
            var query = PhysicsRayQueryParameters3D.Create(listenerPos, listenerPos + dir * MaxProbeDistanceM);
            query.CollideWithAreas = false;
            var hit = space.IntersectRay(query);
            if (hit.Count > 0)
            {
                hits++;
                Vector3 hitPos = hit["position"].AsVector3();
                distSum += listenerPos.DistanceTo(hitPos);
            }
        }

        _lastEnclosure01 = hits / (float)EnclosureDirs.Length;
        float avgRadius = hits > 0 ? distSum / hits : MaxProbeDistanceM;
        float volume = 4.18879f * avgRadius * avgRadius * avgRadius;
        float area = 12.56637f * avgRadius * avgRadius;
        _lastRt60Sec = Math.Clamp((0.161f * Math.Max(1.0f, volume)) / Math.Max(1.0f, area * 0.32f), 0.15f, 3.5f);

        _busDirector?.SetAcousticEnvironment(_lastEnclosure01, 0.25f);
    }

    public float EvaluateSourceOcclusion01(Vector3 sourcePos, Vector3 listenerPos)
    {
        World3D? world = GetWorld3D();
        if (world is null)
        {
            return 0.0f;
        }
        PhysicsDirectSpaceState3D space = world.DirectSpaceState;
        var query = PhysicsRayQueryParameters3D.Create(sourcePos, listenerPos);
        query.CollideWithAreas = false;
        var hit = space.IntersectRay(query);
        return hit.Count > 0 ? 0.78f : 0.0f;
    }
}
