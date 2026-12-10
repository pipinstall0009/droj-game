#nullable enable
using Godot;
using System;

namespace Droj.Game.CombatAnim;

/// <summary>
/// Drives Godot 4 AnimationTree for combat: StateMachine travel, BlendSpace2D directional
/// lock-on strafe, OneShot parry/hit-reaction layers, and root-motion velocity extraction.
/// </summary>
public sealed partial class CombatAnimationTreeDriverCSharp : Node
{
    [Export] public NodePath AnimationTreePath { get; set; } = new();
    [Export] public string StateMachinePlaybackParam { get; set; } = "parameters/CombatStateMachine/playback";
    [Export] public string StrafeBlendParam { get; set; } = "parameters/StrafeBlend/blend_position";
    [Export] public string HitReactOneShotParam { get; set; } = "parameters/HitReactOneShot/request";
    [Export] public string ParryOneShotParam { get; set; } = "parameters/ParryOneShot/request";

    private AnimationTree? _animTree;
    private AnimationNodeStateMachinePlayback? _playback;
    private Vector2 _currentStrafe;
    private Vector2 _targetStrafe;

    public override void _Ready()
    {
        _animTree = GetNodeOrNull<AnimationTree>(AnimationTreePath);
        if (_animTree is not null)
        {
            _animTree.Active = true;
            _playback = _animTree.Get(StateMachinePlaybackParam).As<AnimationNodeStateMachinePlayback>();
        }
    }

    public override void _Process(double delta)
    {
        if (_animTree is null) return;
        float dt = Math.Clamp((float)delta, 0.0f, 0.1f);
        _currentStrafe = _currentStrafe.Lerp(_targetStrafe, Math.Clamp(dt * 12.0f, 0.0f, 1.0f));
        _animTree.Set(StrafeBlendParam, _currentStrafe);
    }

    public void TravelToCombatState(string stateName)
    {
        if (_playback is null || string.IsNullOrEmpty(stateName)) return;
        _playback.Travel(stateName);
    }

    public void SetLockOnStrafeInput(Vector2 localMoveXz)
    {
        _targetStrafe = localMoveXz.LimitLength(1.0f);
    }

    public void TriggerHitReactionOneShot()
    {
        _animTree?.Set(HitReactOneShotParam, (int)AnimationNodeOneShot.OneShotRequest.Fire);
    }

    public void TriggerParryOneShot()
    {
        _animTree?.Set(ParryOneShotParam, (int)AnimationNodeOneShot.OneShotRequest.Fire);
    }

    public Vector3 ExtractRootMotionVelocity(Basis characterBasis, double delta)
    {
        if (_animTree is null || delta <= 0.0001) return Vector3.Zero;
        Vector3 localDelta = _animTree.GetRootMotionPosition();
        return (characterBasis * localDelta) / (float)delta;
    }
}
