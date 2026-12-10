#nullable enable
using Godot;
using System;

namespace Droj.Game.CombatAnim;

/// <summary>
/// Sekiro/Souls-inspired Posture, Poise, Hyper-Armor, and Deflect engine.
/// Repeated guard-mashing narrows the deflect window; perfect deflects never break posture.
/// </summary>
public sealed partial class PostureDeflectAndPoiseCSharp : Node
{
    public enum Outcome
    {
        UnblockedHit = 0,
        GuardBlock = 1,
        PerfectDeflect = 2,
        GuardBroken = 3,
        HyperArmorTrade = 4
    }

    public readonly record struct Resolution(
        Outcome Outcome,
        float HpDamageTaken,
        float AttackerPostureDamage,
        bool RiposteOpened,
        float HitstopSec);

    [Export] public float MaxHp { get; set; } = 100.0f;
    [Export] public float MaxPosture { get; set; } = 100.0f;
    [Export] public float BaseDeflectWindowSec { get; set; } = 0.18f;
    [Export] public float MinDeflectWindowSec { get; set; } = 0.065f;
    [Export] public float PostureRegenPerSec { get; set; } = 22.0f;

    public float CurrentHp { get; private set; } = 100.0f;
    public float CurrentPosture { get; private set; }
    public bool IsGuardBroken => _guardBreakTimer > 0.0f;
    public bool IsDeflectWindowOpen => _deflectTimer > 0.0f;

    private bool _holdingGuard;
    private float _deflectTimer;
    private float _mashPenaltyTimer;
    private int _mashCount;
    private float _timeSinceHit = 10.0f;
    private float _guardBreakTimer;
    private bool _hyperArmor;
    private float _poise = 50.0f;

    public override void _Ready()
    {
        CurrentHp = MaxHp;
    }

    public override void _Process(double delta)
    {
        Step((float)delta);
    }

    public float GetActiveDeflectWindowSec()
    {
        float penalty = Math.Min(_mashCount, 4) * 0.028f;
        return Math.Max(MinDeflectWindowSec, BaseDeflectWindowSec - penalty);
    }

    public void PressGuardOrDeflect()
    {
        if (_guardBreakTimer > 0.0f) return;
        _holdingGuard = true;
        _deflectTimer = GetActiveDeflectWindowSec();
        if (_mashPenaltyTimer > 0.0f) _mashCount++;
        _mashPenaltyTimer = 0.55f;
    }

    public void ReleaseGuard()
    {
        _holdingGuard = false;
        _deflectTimer = 0.0f;
    }

    public void SetHyperArmor(bool active, float poiseBonus = 40.0f)
    {
        _hyperArmor = active;
        _poise = active ? 50.0f + Math.Max(0.0f, poiseBonus) : 50.0f;
    }

    public void Step(float delta)
    {
        float dt = Math.Clamp(delta, 0.0f, 0.05f);
        _timeSinceHit += dt;

        if (_deflectTimer > 0.0f) _deflectTimer = Math.Max(0.0f, _deflectTimer - dt);
        if (_mashPenaltyTimer > 0.0f)
        {
            _mashPenaltyTimer = Math.Max(0.0f, _mashPenaltyTimer - dt);
            if (_mashPenaltyTimer == 0.0f) _mashCount = 0;
        }
        if (_guardBreakTimer > 0.0f) _guardBreakTimer = Math.Max(0.0f, _guardBreakTimer - dt);

        if (_timeSinceHit >= 1.15f && _guardBreakTimer == 0.0f)
        {
            float hpRatio = Math.Clamp(CurrentHp / Math.Max(1.0f, MaxHp), 0.15f, 1.0f);
            float guardMult = _holdingGuard ? 1.45f : 1.0f;
            CurrentPosture = Math.Max(0.0f, CurrentPosture - PostureRegenPerSec * hpRatio * guardMult * dt);
        }
    }

    public Resolution ResolveIncomingStrike(float hpDamage, float postureDamage, float poiseDamage, bool unblockable)
    {
        _timeSinceHit = 0.0f;

        if (!unblockable && _deflectTimer > 0.0f && _guardBreakTimer == 0.0f)
        {
            CurrentPosture = Math.Min(MaxPosture * 0.98f, CurrentPosture + postureDamage * 0.25f);
            return new Resolution(Outcome.PerfectDeflect, 0.0f, postureDamage * 1.45f, false, 0.095f);
        }

        if (!unblockable && _holdingGuard && _guardBreakTimer == 0.0f)
        {
            CurrentPosture += postureDamage;
            if (CurrentPosture >= MaxPosture)
            {
                CurrentPosture = 0.0f;
                _guardBreakTimer = 1.65f;
                _holdingGuard = false;
                return new Resolution(Outcome.GuardBroken, 0.0f, 0.0f, true, 0.13f);
            }
            return new Resolution(Outcome.GuardBlock, 0.0f, 0.0f, false, 0.045f);
        }

        float mult = _guardBreakTimer > 0.0f ? 1.75f : 1.0f;
        float dmg = hpDamage * mult;
        CurrentHp = Math.Max(0.0f, CurrentHp - dmg);
        CurrentPosture = Math.Min(MaxPosture, CurrentPosture + postureDamage * 0.55f);
        _guardBreakTimer = 0.0f;

        if (_hyperArmor && poiseDamage < _poise)
        {
            _poise -= poiseDamage;
            return new Resolution(Outcome.HyperArmorTrade, dmg, 0.0f, false, 0.065f);
        }
        return new Resolution(Outcome.UnblockedHit, dmg, 0.0f, false, 0.065f);
    }
}
