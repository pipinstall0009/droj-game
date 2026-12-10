#nullable enable
using System;
using Godot;

namespace Droj.Game.CombatAnim;

/// <summary>
/// C# Combat Camera Trauma, Hitstop Time-Dilation, Wall-Clip SpringArm,
/// and Finisher Orbit Rig for AAA tactile combat impact.
/// </summary>
public partial class CombatCameraAndHitstopRigCSharp : Node3D
{
    [Export] public NodePath FollowTargetPath { get; set; } = new();
    [Export] public NodePath CameraPath { get; set; } = new();
    [Export] public float DefaultArmLengthMeters { get; set; } = 3.6f;
    [Export] public float LockOnArmLengthMeters { get; set; } = 4.2f;
    [Export] public float ShoulderOffsetX { get; set; } = 0.55f;
    [Export] public float PivotHeightMeters { get; set; } = 1.48f;
    [Export] public uint WallCollisionMask { get; set; } = 1u;

    private Node3D? _followTarget;
    private Camera3D? _camera;
    private Node3D? _lockOnTarget;

    private float _yawRad;
    private float _pitchRad = -0.22f;
    private float _currentArmMeters = 3.6f;
    private float _trauma;
    private float _fovKickDeg;
    private float _baseFov = 70.0f;
    private float _hitstopTimer;

    private bool _finisherOrbitActive;
    private float _finisherElapsed;
    private float _finisherDuration = 1.85f;
    private float _finisherStartYaw;
    private Vector3 _finisherMidpoint;

    private readonly RandomNumberGenerator _rng = new();

    public override void _Ready()
    {
        _rng.Seed = 0xCA3E8A02;
        _followTarget = GetNodeOrNull<Node3D>(FollowTargetPath);
        _camera = GetNodeOrNull<Camera3D>(CameraPath);
        if (_camera is not null)
        {
            _baseFov = _camera.Fov;
        }
    }

    public void SetLockOnTarget(Node3D? target) => _lockOnTarget = target;

    public void TriggerHitstopAndTrauma(float hitstopSec, float traumaAmount, float fovKickDeg = -2.5f)
    {
        _hitstopTimer = Mathf.Max(_hitstopTimer, Mathf.Clamp(hitstopSec, 0.0f, 0.25f));
        _trauma = Mathf.Min(1.0f, _trauma + Mathf.Clamp(traumaAmount, 0.0f, 1.0f));
        _fovKickDeg = Mathf.Clamp(_fovKickDeg + fovKickDeg, -10.0f, 10.0f);
        if (_hitstopTimer > 0.001f)
        {
            Engine.TimeScale = 0.06f;
        }
    }

    public void BeginFinisherOrbit(Vector3 attackerPos, Vector3 victimPos, float durationSec = 1.85f)
    {
        _finisherOrbitActive = true;
        _finisherElapsed = 0.0f;
        _finisherDuration = Mathf.Max(0.4f, durationSec);
        _finisherMidpoint = (attackerPos + victimPos) * 0.5f + Vector3.Up * 1.15f;
        _finisherStartYaw = _yawRad;
    }

    public override void _Process(double delta)
    {
        float unscaledDt = Mathf.Clamp((float)delta / Mathf.Max(0.05f, (float)Engine.TimeScale), 0.0005f, 0.05f);
        if (_hitstopTimer > 0.0f)
        {
            _hitstopTimer = Mathf.Max(0.0f, _hitstopTimer - unscaledDt);
            if (_hitstopTimer == 0.0f)
            {
                Engine.TimeScale = 1.0f;
            }
        }

        if (_followTarget is null || _camera is null)
        {
            return;
        }

        if (_finisherOrbitActive)
        {
            StepFinisherOrbit(unscaledDt);
            return;
        }

        Vector3 pivot = _followTarget.GlobalPosition + Vector3.Up * PivotHeightMeters;
        if (_lockOnTarget is not null && GodotObject.IsInstanceValid(_lockOnTarget))
        {
            Vector3 toEnemy = (_lockOnTarget.GlobalPosition + Vector3.Up * 1.1f) - pivot;
            if (toEnemy.LengthSquared() > 0.01f)
            {
                float targetYaw = Mathf.Atan2(-toEnemy.X, -toEnemy.Z);
                float horiz = Mathf.Max(0.2f, Mathf.Sqrt(toEnemy.X * toEnemy.X + toEnemy.Z * toEnemy.Z));
                float targetPitch = Mathf.Clamp(Mathf.Atan2(toEnemy.Y, horiz) - 0.16f, -0.85f, 0.45f);
                _yawRad = Mathf.LerpAngle(_yawRad, targetYaw, 1.0f - Mathf.Exp(-9.0f * unscaledDt));
                _pitchRad = Mathf.Lerp(_pitchRad, targetPitch, 1.0f - Mathf.Exp(-8.0f * unscaledDt));
            }
        }

        float desiredArm = _lockOnTarget is not null ? LockOnArmLengthMeters : DefaultArmLengthMeters;
        _currentArmMeters = Mathf.Lerp(_currentArmMeters, desiredArm, 1.0f - Mathf.Exp(-7.0f * unscaledDt));

        Basis camBasis = Basis.FromEuler(new Vector3(_pitchRad, _yawRad, 0.0f));
        Vector3 desiredPos = pivot + camBasis.X * ShoulderOffsetX + camBasis.Z * _currentArmMeters;
        _camera.GlobalPosition = ResolveWallClip(pivot, desiredPos);

        Vector3 focus = pivot + camBasis.X * (ShoulderOffsetX * 0.45f);
        if (_lockOnTarget is not null && GodotObject.IsInstanceValid(_lockOnTarget))
        {
            focus = focus.Lerp(_lockOnTarget.GlobalPosition + Vector3.Up * 1.1f, 0.42f);
        }
        _camera.LookAt(focus, Vector3.Up);
        ApplyTraumaAndFov(unscaledDt);
    }

    private void StepFinisherOrbit(float dt)
    {
        if (_camera is null) return;
        _finisherElapsed += dt;
        float t = Mathf.Clamp(_finisherElapsed / _finisherDuration, 0.0f, 1.0f);
        float yaw = _finisherStartYaw + Mathf.Lerp(0.55f, -0.75f, t);
        float radius = Mathf.Lerp(2.8f, 2.2f, Mathf.Sin(t * Mathf.Pi));
        _camera.GlobalPosition = _finisherMidpoint + new Vector3(Mathf.Sin(yaw) * radius, 0.55f, Mathf.Cos(yaw) * radius);
        _camera.LookAt(_finisherMidpoint, Vector3.Up);
        ApplyTraumaAndFov(dt);
        if (t >= 1.0f)
        {
            _finisherOrbitActive = false;
        }
    }

    private Vector3 ResolveWallClip(Vector3 pivot, Vector3 desiredPos)
    {
        var space = GetViewport()?.World3D?.DirectSpaceState;
        if (space is null) return desiredPos;
        var query = PhysicsRayQueryParameters3D.Create(pivot, desiredPos, WallCollisionMask);
        var hit = space.IntersectRay(query);
        if (hit.Count == 0) return desiredPos;
        return hit["position"].AsVector3() + hit["normal"].AsVector3().Normalized() * 0.18f;
    }

    private void ApplyTraumaAndFov(float dt)
    {
        if (_camera is null) return;
        _trauma = Mathf.Max(0.0f, _trauma - dt * 1.65f);
        float shake = _trauma * _trauma;
        _camera.HOffset = shake > 0.001f ? _rng.RandfRange(-0.14f, 0.14f) * shake : 0.0f;
        _camera.VOffset = shake > 0.001f ? _rng.RandfRange(-0.14f, 0.14f) * shake : 0.0f;
        _fovKickDeg = Mathf.Lerp(_fovKickDeg, 0.0f, 1.0f - Mathf.Exp(-10.0f * dt));
        _camera.Fov = Mathf.Clamp(_baseFov + _fovKickDeg, 55.0f, 92.0f);
    }
}
