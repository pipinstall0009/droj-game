#nullable enable
using System;
using System.Collections.Generic;
using Godot;

namespace Droj.Game.CombatAnim;

public enum BossCombatPhase : byte
{
    Phase1Duelist = 0,
    Phase2AshAwakened = 1,
    Phase3Desperation = 2
}

public enum BossSignatureMove : byte
{
    Idle = 0,
    ThreeHitSlashCombo = 1,
    GapCloserThrust = 2,
    PerilousSweep = 3,
    SpinningAshWhirl = 4,
    PhaseTransitionNova = 5,
    StaggeredKneel = 6
}

public enum ExecutionChoreographyKind : byte
{
    None = 0,
    FrontRiposte = 1,
    BackstabExecute = 2,
    DeathblowPhaseBreak = 3
}

public sealed record BossMoveDefinition(
    BossSignatureMove Move,
    float MinRangeMeters,
    float MaxRangeMeters,
    float CooldownSec,
    float StaminaCost,
    float DurationSec,
    BossCombatPhase MinPhase,
    bool IsUnblockable,
    string AnimationStateName);

/// <summary>
/// C# Boss multi-phase AI director with input-reading punish windows, stamina budgeting,
/// and synchronized attacker-victim execution/riposte choreography.
/// </summary>
public partial class BossChoreographyAndFinisherCSharp : Node
{
    [Export] public float MaxStamina { get; set; } = 100.0f;
    [Export] public float StaminaRegenPerSec { get; set; } = 22.0f;
    [Export] public float Phase2HpThreshold { get; set; } = 0.65f;
    [Export] public float Phase3HpThreshold { get; set; } = 0.30f;

    private sealed class MoveSlot
    {
        public BossMoveDefinition Def { get; init; } = null!;
        public float CooldownRemaining { get; set; }
    }

    private readonly List<MoveSlot> _moves = new();
    private readonly RandomNumberGenerator _rng = new();

    private BossCombatPhase _phase = BossCombatPhase.Phase1Duelist;
    private BossSignatureMove _activeMove = BossSignatureMove.Idle;
    private float _moveTimer;
    private float _stamina = 100.0f;

    // Synchronized finisher state
    private bool _finisherActive;
    private ExecutionChoreographyKind _finisherKind = ExecutionChoreographyKind.None;
    private Node3D? _attackerNode;
    private Node3D? _victimNode;
    private float _finisherElapsed;
    private float _finisherDuration = 1.85f;
    private float _firstHitTime = 0.45f;
    private float _finalHitTime = 1.32f;
    private bool _firstHitDone;
    private bool _finalHitDone;
    private float _finisherTotalDamage;

    public event Action<BossCombatPhase>? OnBossPhaseChanged;
    public event Action<BossSignatureMove, string, bool>? OnBossMoveStarted;
    public event Action<ExecutionChoreographyKind, Node3D?, float>? OnFinisherImpactTick;
    public event Action<ExecutionChoreographyKind>? OnFinisherCompleted;

    public BossCombatPhase CurrentPhase => _phase;
    public bool IsFinisherActive => _finisherActive;

    public void InitializeDefaultMoves(ulong deterministicSeed)
    {
        _rng.Seed = deterministicSeed;
        _moves.Clear();
        RegisterMove(new BossMoveDefinition(BossSignatureMove.ThreeHitSlashCombo, 0.0f, 3.2f, 1.4f, 18.0f, 1.45f, BossCombatPhase.Phase1Duelist, false, "boss_slash_combo"));
        RegisterMove(new BossMoveDefinition(BossSignatureMove.GapCloserThrust, 3.4f, 10.5f, 3.0f, 25.0f, 1.15f, BossCombatPhase.Phase1Duelist, false, "boss_lunge_thrust"));
        RegisterMove(new BossMoveDefinition(BossSignatureMove.PerilousSweep, 0.0f, 3.6f, 4.5f, 28.0f, 1.55f, BossCombatPhase.Phase1Duelist, true, "boss_perilous_sweep"));
        RegisterMove(new BossMoveDefinition(BossSignatureMove.SpinningAshWhirl, 1.5f, 5.5f, 6.0f, 35.0f, 1.90f, BossCombatPhase.Phase2AshAwakened, false, "boss_ash_whirl"));
        _stamina = MaxStamina;
        _phase = BossCombatPhase.Phase1Duelist;
        _activeMove = BossSignatureMove.Idle;
        _moveTimer = 0.0f;
    }

    public void RegisterMove(BossMoveDefinition def)
    {
        _moves.Add(new MoveSlot { Def = def, CooldownRemaining = 0.0f });
    }

    public BossSignatureMove StepBossDecision(
        float dt,
        float hpRatio,
        float postureRatio,
        float distanceToPlayerMeters,
        bool playerHealing)
    {
        float step = Mathf.Clamp(dt, 0.0f, 0.05f);
        foreach (var slot in _moves)
        {
            slot.CooldownRemaining = Mathf.Max(0.0f, slot.CooldownRemaining - step);
        }

        var desiredPhase = hpRatio <= Phase3HpThreshold
            ? BossCombatPhase.Phase3Desperation
            : (hpRatio <= Phase2HpThreshold ? BossCombatPhase.Phase2AshAwakened : BossCombatPhase.Phase1Duelist);

        if (desiredPhase > _phase)
        {
            _phase = desiredPhase;
            _activeMove = BossSignatureMove.PhaseTransitionNova;
            _moveTimer = 2.1f;
            _stamina = MaxStamina;
            OnBossPhaseChanged?.Invoke(_phase);
            OnBossMoveStarted?.Invoke(_activeMove, "boss_phase_nova", true);
            return _activeMove;
        }

        if (postureRatio >= 1.0f)
        {
            _activeMove = BossSignatureMove.StaggeredKneel;
            _moveTimer = 2.4f;
            OnBossMoveStarted?.Invoke(_activeMove, "boss_stagger_kneel", false);
            return _activeMove;
        }

        if (_moveTimer > 0.0f)
        {
            _moveTimer = Mathf.Max(0.0f, _moveTimer - step);
            if (_moveTimer == 0.0f)
            {
                _activeMove = BossSignatureMove.Idle;
            }
            return _activeMove;
        }

        _stamina = Mathf.Min(MaxStamina, _stamina + StaminaRegenPerSec * step);

        if (playerHealing && distanceToPlayerMeters > 3.2f)
        {
            foreach (var slot in _moves)
            {
                if (slot.Def.Move == BossSignatureMove.GapCloserThrust &&
                    slot.Def.MinPhase <= _phase &&
                    slot.CooldownRemaining <= 0.0f &&
                    _stamina >= slot.Def.StaminaCost)
                {
                    CommitMove(slot);
                    return _activeMove;
                }
            }
        }

        var candidates = new List<MoveSlot>(_moves.Count);
        foreach (var slot in _moves)
        {
            if (slot.Def.MinPhase <= _phase &&
                slot.CooldownRemaining <= 0.0f &&
                _stamina >= slot.Def.StaminaCost &&
                distanceToPlayerMeters >= slot.Def.MinRangeMeters &&
                distanceToPlayerMeters <= slot.Def.MaxRangeMeters)
            {
                candidates.Add(slot);
            }
        }

        if (candidates.Count > 0)
        {
            int idx = (int)(_rng.Randi() % (uint)candidates.Count);
            CommitMove(candidates[idx]);
        }

        return _activeMove;
    }

    public bool TryBeginSynchronizedFinisher(
        ExecutionChoreographyKind kind,
        Node3D attacker,
        Node3D victim,
        float standOffsetMeters,
        float totalDamage)
    {
        if (_finisherActive || kind == ExecutionChoreographyKind.None)
        {
            return false;
        }

        _finisherActive = true;
        _finisherKind = kind;
        _attackerNode = attacker;
        _victimNode = victim;
        _finisherElapsed = 0.0f;
        _firstHitDone = false;
        _finalHitDone = false;
        _finisherTotalDamage = Mathf.Max(0.0f, totalDamage);

        Vector3 victimFwd = -victim.GlobalTransform.Basis.Z.Normalized();
        float sign = kind == ExecutionChoreographyKind.BackstabExecute ? -1.0f : 1.0f;
        Vector3 lockedAttackerPos = victim.GlobalPosition + victimFwd * (standOffsetMeters * sign);
        lockedAttackerPos.Y = victim.GlobalPosition.Y;

        attacker.GlobalPosition = lockedAttackerPos;
        attacker.LookAt(victim.GlobalPosition, Vector3.Up);
        return true;
    }

    public float StepFinisher(float dt)
    {
        if (!_finisherActive)
        {
            return 0.0f;
        }

        _finisherElapsed += Mathf.Clamp(dt, 0.0f, 0.05f);
        float dealt = 0.0f;

        if (!_firstHitDone && _finisherElapsed >= _firstHitTime)
        {
            _firstHitDone = true;
            float dmg = _finisherTotalDamage * 0.35f;
            dealt += dmg;
            OnFinisherImpactTick?.Invoke(_finisherKind, _victimNode, dmg);
        }
        if (!_finalHitDone && _finisherElapsed >= _finalHitTime)
        {
            _finalHitDone = true;
            float dmg = _finisherTotalDamage * 0.65f;
            dealt += dmg;
            OnFinisherImpactTick?.Invoke(_finisherKind, _victimNode, dmg);
        }

        if (_finisherElapsed >= _finisherDuration)
        {
            _finisherActive = false;
            var finishedKind = _finisherKind;
            _finisherKind = ExecutionChoreographyKind.None;
            OnFinisherCompleted?.Invoke(finishedKind);
        }

        return dealt;
    }

    private void CommitMove(MoveSlot slot)
    {
        _stamina -= slot.Def.StaminaCost;
        slot.CooldownRemaining = slot.Def.CooldownSec;
        _activeMove = slot.Def.Move;
        _moveTimer = slot.Def.DurationSec;
        OnBossMoveStarted?.Invoke(_activeMove, slot.Def.AnimationStateName, slot.Def.IsUnblockable);
    }
}
