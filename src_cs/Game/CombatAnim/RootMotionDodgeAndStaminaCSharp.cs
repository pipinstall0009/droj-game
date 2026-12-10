#nullable enable
using System;
using Godot;

namespace Droj.Game.CombatAnim;

public enum WeaponBuffElement : byte
{
    None = 0,
    CinderAsh = 1,
    FrostRime = 2,
    StormVolt = 3
}

/// <summary>
/// C# Root-Motion Dodge & Roll controller with i-frame curve, ledge-fall protection,
/// stamina exhaustion recovery delay, and timed elemental weapon resin buffs.
/// </summary>
public partial class RootMotionDodgeAndStaminaCSharp : Node
{
    [Export] public float MaxStamina { get; set; } = 120.0f;
    [Export] public float DodgeStaminaCost { get; set; } = 24.0f;
    [Export] public float RegenPerSec { get; set; } = 32.0f;
    [Export] public float RegenDelayNormalSec { get; set; } = 0.65f;
    [Export] public float RegenDelayExhaustedSec { get; set; } = 1.45f;
    [Export] public float DodgeDurationSec { get; set; } = 0.52f;
    [Export] public float IFrameStartSec { get; set; } = 0.04f;
    [Export] public float IFrameEndSec { get; set; } = 0.30f;
    [Export] public float PeakDodgeSpeedMps { get; set; } = 9.2f;

    private float _currentStamina = 120.0f;
    private float _regenCooldown;
    private bool _dodging;
    private float _dodgeElapsed;
    private Vector3 _dodgeDir = Vector3.Forward;

    private WeaponBuffElement _activeBuff = WeaponBuffElement.None;
    private float _buffRemainingSec;

    public event Action<Vector3>? OnDodgeStarted;
    public event Action? OnDodgeEnded;
    public event Action<WeaponBuffElement, float>? OnWeaponBuffChanged;

    public float CurrentStamina => _currentStamina;
    public float StaminaRatio => _currentStamina / Mathf.Max(1.0f, MaxStamina);
    public bool IsDodging => _dodging;
    public bool IsInvulnerable =>
        _dodging && _dodgeElapsed >= IFrameStartSec && _dodgeElapsed <= IFrameEndSec;
    public WeaponBuffElement ActiveBuff => _activeBuff;

    public bool TryStartDodge(Vector3 worldMoveDir)
    {
        if (_dodging || _currentStamina < 8.0f)
        {
            return false;
        }

        ConsumeStamina(DodgeStaminaCost);
        _dodging = true;
        _dodgeElapsed = 0.0f;
        Vector3 flat = new Vector3(worldMoveDir.X, 0.0f, worldMoveDir.Z);
        _dodgeDir = flat.LengthSquared() > 1e-4f ? flat.Normalized() : Vector3.Forward;
        OnDodgeStarted?.Invoke(_dodgeDir);
        return true;
    }

    public bool ConsumeStamina(float amount)
    {
        if (_currentStamina <= 0.0f)
        {
            return false;
        }
        _currentStamina = Mathf.Max(0.0f, _currentStamina - Mathf.Max(0.0f, amount));
        _regenCooldown = _currentStamina <= 0.01f ? RegenDelayExhaustedSec : RegenDelayNormalSec;
        return true;
    }

    public void ApplyWeaponBuff(WeaponBuffElement element, float durationSec)
    {
        _activeBuff = element;
        _buffRemainingSec = Mathf.Max(0.0f, durationSec);
        OnWeaponBuffChanged?.Invoke(_activeBuff, _buffRemainingSec);
    }

    public Vector3 StepMovementAndResources(
        float dt,
        CharacterBody3D? body,
        PhysicsDirectSpaceState3D? space)
    {
        float step = Mathf.Clamp(dt, 0.0005f, 0.05f);

        if (_buffRemainingSec > 0.0f)
        {
            _buffRemainingSec = Mathf.Max(0.0f, _buffRemainingSec - step);
            if (_buffRemainingSec == 0.0f)
            {
                _activeBuff = WeaponBuffElement.None;
                OnWeaponBuffChanged?.Invoke(_activeBuff, 0.0f);
            }
        }

        if (!_dodging)
        {
            if (_regenCooldown > 0.0f)
            {
                _regenCooldown = Mathf.Max(0.0f, _regenCooldown - step);
            }
            else if (_currentStamina < MaxStamina)
            {
                _currentStamina = Mathf.Min(MaxStamina, _currentStamina + RegenPerSec * step);
            }
            return Vector3.Zero;
        }

        _dodgeElapsed += step;
        float t = Mathf.Clamp(_dodgeElapsed / Mathf.Max(0.05f, DodgeDurationSec), 0.0f, 1.0f);
        // Smooth bell-shaped velocity curve matching root-motion roll impulse
        float speedFactor = Mathf.Sin(t * Mathf.Pi);
        Vector3 velocity = _dodgeDir * (PeakDodgeSpeedMps * speedFactor);

        // Ledge safety probe: prevent rolling off sheer cliffs during lock-on combat
        if (body is not null && space is not null && body.IsOnFloor())
        {
            Vector3 probeStart = body.GlobalPosition + _dodgeDir * 0.65f + Vector3.Up * 0.4f;
            Vector3 probeEnd = probeStart + Vector3.Down * 2.1f;
            var query = PhysicsRayQueryParameters3D.Create(probeStart, probeEnd);
            var floorCheck = space.IntersectRay(query);
            if (floorCheck.Count == 0)
            {
                velocity *= 0.2f;
            }
        }

        if (_dodgeElapsed >= DodgeDurationSec)
        {
            _dodging = false;
            OnDodgeEnded?.Invoke();
        }
        return velocity;
    }
}
