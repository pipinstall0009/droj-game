#nullable enable
using Godot;
using System;

namespace Droj.Game.VisualAudio;

/// <summary>
/// Controls Camera3D 6-DOF trauma shake, underdamped spring FOV punch on parry/dash,
/// and smooth Depth-of-Field focal tracking.
/// </summary>
public sealed partial class CinematicCameraFxCSharp : Node
{
    [Export] public NodePath CameraPath { get; set; } = new();
    [Export] public float BaseFovDeg { get; set; } = 68.0f;

    private Camera3D? _camera;
    private float _trauma;
    private float _elapsed;
    private float _fovOffset;
    private float _fovVelocity;
    private float _targetFocusDist = 12.0f;
    private float _currentFocusDist = 12.0f;

    public float CurrentTrauma => _trauma;
    public float CurrentFocusDistance => _currentFocusDist;

    public override void _Ready()
    {
        _camera = GetNodeOrNull<Camera3D>(CameraPath);
    }

    public override void _Process(double delta)
    {
        float dt = Math.Clamp((float)delta, 0.0f, 0.05f);
        _elapsed += dt;
        _trauma = Math.Max(0.0f, _trauma - dt * 1.65f);

        float shake = _trauma * _trauma;
        float t = _elapsed * 22.0f;

        const float stiffness = 140.0f;
        const float damping = 18.0f;
        float accel = -stiffness * _fovOffset - damping * _fovVelocity;
        _fovVelocity += accel * dt;
        _fovOffset += _fovVelocity * dt;

        _currentFocusDist = Mathf.Lerp(_currentFocusDist, _targetFocusDist, Math.Clamp(dt * 7.5f, 0.0f, 1.0f));

        if (_camera is null) return;

        _camera.HOffset = PseudoNoise(t + 11.0f) * 0.18f * shake;
        _camera.VOffset = PseudoNoise(t + 37.0f) * 0.16f * shake;
        _camera.Fov = Math.Clamp(BaseFovDeg + _fovOffset, 42.0f, 102.0f);
        if (_camera.Attributes is CameraAttributesPractical cap)
        {
            cap.DofBlurFarDistance = _currentFocusDist + 14.0f;
        }
    }

    public void AddTrauma(float amount01)
    {
        _trauma = Math.Clamp(_trauma + Math.Max(0.0f, amount01), 0.0f, 1.0f);
    }

    public void TriggerFovPunch(float deltaDeg)
    {
        _fovOffset = Math.Clamp(_fovOffset + deltaDeg, -12.0f, 16.0f);
    }

    public void SetTargetFocusDistance(float distanceM)
    {
        _targetFocusDist = Math.Clamp(distanceM, 0.5f, 120.0f);
    }

    private static float PseudoNoise(float x)
    {
        return MathF.Sin(x) * 0.55f +
               MathF.Sin(x * 2.37f + 1.3f) * 0.30f +
               MathF.Sin(x * 5.13f + 2.7f) * 0.15f;
    }
}
