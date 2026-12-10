#nullable enable
using System;
using System.Collections.Generic;
using Godot;

namespace Droj.Game.CombatAnim;

public enum StatusElementKind : byte
{
    Frostbite = 0,
    CinderBurn = 1,
    StormShock = 2
}

public sealed class StatusMeter
{
    public float Buildup { get; set; }
    public float Threshold { get; set; } = 100.0f;
    public bool Active { get; set; }
    public float ActiveRemainingSec { get; set; }
    public float DecayPerSec { get; set; } = 14.0f;
}

/// <summary>
/// C# Elemental Status & Poise Threshold system for combat entities:
/// - Frostbite: slows animation playback & increases posture damage taken
/// - CinderBurn: continuous thermal DoT & armor weakening
/// - StormShock: triggers immediate micro-stagger & posture burst
/// </summary>
public sealed class ElementalStatusAndPoiseCSharp
{
    private readonly Dictionary<StatusElementKind, StatusMeter> _meters = new()
    {
        [StatusElementKind.Frostbite] = new StatusMeter { Threshold = 100.0f, DecayPerSec = 12.0f },
        [StatusElementKind.CinderBurn] = new StatusMeter { Threshold = 90.0f, DecayPerSec = 15.0f },
        [StatusElementKind.StormShock] = new StatusMeter { Threshold = 85.0f, DecayPerSec = 16.0f }
    };

    public event Action<StatusElementKind>? OnStatusProcced;
    public event Action<StatusElementKind>? OnStatusExpired;

    public bool IsFrostbitten => _meters[StatusElementKind.Frostbite].Active;
    public bool IsBurning => _meters[StatusElementKind.CinderBurn].Active;
    public bool IsShocked => _meters[StatusElementKind.StormShock].Active;

    public float GetAnimationSpeedMultiplier() => IsFrostbitten ? 0.78f : 1.0f;
    public float GetPostureDamageTakenMultiplier() => IsFrostbitten ? 1.25f : 1.0f;

    public bool ApplyElementalBuildup(StatusElementKind kind, float amount)
    {
        var meter = _meters[kind];
        if (meter.Active)
        {
            return false;
        }
        meter.Buildup = Mathf.Min(meter.Threshold, meter.Buildup + Mathf.Max(0.0f, amount));
        if (meter.Buildup >= meter.Threshold)
        {
            meter.Buildup = 0.0f;
            meter.Active = true;
            meter.ActiveRemainingSec = kind == StatusElementKind.Frostbite ? 8.0f : (kind == StatusElementKind.CinderBurn ? 6.0f : 3.5f);
            meter.Threshold *= 1.25f; // Diminishing returns per proc
            OnStatusProcced?.Invoke(kind);
            return true;
        }
        return false;
    }

    public float StepStatuses(float dt)
    {
        float step = Mathf.Clamp(dt, 0.0f, 0.05f);
        float burnDotDamage = 0.0f;

        foreach (var kvp in _meters)
        {
            var meter = kvp.Value;
            if (meter.Active)
            {
                if (kvp.Key == StatusElementKind.CinderBurn)
                {
                    burnDotDamage += 14.0f * step;
                }
                meter.ActiveRemainingSec = Mathf.Max(0.0f, meter.ActiveRemainingSec - step);
                if (meter.ActiveRemainingSec == 0.0f)
                {
                    meter.Active = false;
                    OnStatusExpired?.Invoke(kvp.Key);
                }
            }
            else if (meter.Buildup > 0.0f)
            {
                meter.Buildup = Mathf.Max(0.0f, meter.Buildup - meter.DecayPerSec * step);
            }
        }
        return burnDotDamage;
    }
}
