#nullable enable
using System;
using Godot;

namespace Droj.Game.Rigging;

/// <summary>
/// C# AnimationTree & AAA SkeletonModifier3D synchronization bridge:
/// - Tracks stance-phase gait weights (left/right foot plant) from locomotion velocity
/// - Drives two-hand offhand grip IK influence smoothly during weapon combos
/// - Feeds hit-impact recoil impulses into chest/spine modifiers
/// </summary>
public partial class AaaRigAnimationSyncCSharp : Node
{
    [Export] public NodePath AnimationTreePath { get; set; } = new();
    [Export] public NodePath RigModifierPath { get; set; } = new();
    [Export] public float StridePhaseCycleHz { get; set; } = 1.65f;

    private AnimationTree? _animTree;
    private SwingTwistAndFootLockRigCSharp? _rigMod;
    private float _gaitPhase;

    public override void _Ready()
    {
        _animTree = GetNodeOrNull<AnimationTree>(AnimationTreePath);
        _rigMod = GetNodeOrNull<SwingTwistAndFootLockRigCSharp>(RigModifierPath);
    }

    public void StepRigSync(
        float dt,
        Vector3 horizontalVelocity,
        bool isGrounded,
        bool inCombatLockOn,
        Vector3 lockOnTargetWorld)
    {
        float step = Mathf.Clamp(dt, 0.0005f, 0.05f);
        float speed = new Vector2(horizontalVelocity.X, horizontalVelocity.Z).Length();

        if (isGrounded && speed > 0.35f)
        {
            _gaitPhase = Mathf.PosMod(_gaitPhase + step * StridePhaseCycleHz * Mathf.Clamp(speed / 4.5f, 0.5f, 2.2f), 1.0f);
        }

        if (_rigMod is not null)
        {
            _rigMod.LeftFootInStance = !isGrounded || _gaitPhase < 0.52f;
            _rigMod.RightFootInStance = !isGrounded || _gaitPhase >= 0.48f;
            _rigMod.LookAtEnabled = inCombatLockOn;
            _rigMod.LookAtWorldTarget = lockOnTargetWorld;
        }

        if (_animTree is not null)
        {
            _animTree.Set("parameters/locomotion_speed/blend_amount", Mathf.Clamp(speed / 6.5f, 0.0f, 1.0f));
        }
    }
}
