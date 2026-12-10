using System;
using Droj.Framework.Core;

namespace Droj.Game.Systems;

public readonly struct DamagePacket
{
    public readonly float BaseDamage;
    public readonly float WeaponMultiplier;
    public readonly float CritChance;
    public readonly float CritMultiplier;
    public readonly float TargetArmorMitigation;
    public readonly bool IsPerfectParry;

    public DamagePacket(
        float baseDamage,
        float weaponMultiplier,
        float critChance,
        float critMultiplier,
        float targetArmorMitigation,
        bool isPerfectParry = false)
    {
        BaseDamage = baseDamage;
        WeaponMultiplier = weaponMultiplier;
        CritChance = critChance;
        CritMultiplier = critMultiplier;
        TargetArmorMitigation = targetArmorMitigation;
        IsPerfectParry = isPerfectParry;
    }
}

public readonly struct CombatResult
{
    public readonly float FinalDamage;
    public readonly float ReflectedDamage;
    public readonly bool IsCritical;
    public readonly bool AttackerStaggered;

    public CombatResult(float finalDamage, float reflectedDamage, bool isCritical, bool attackerStaggered)
    {
        FinalDamage = finalDamage;
        ReflectedDamage = reflectedDamage;
        IsCritical = isCritical;
        AttackerStaggered = attackerStaggered;
    }
}

/// <summary>
/// Детерминированный боевой конвейер расчёта урона на readonly-структурах без аллокаций в куче.
/// </summary>
public sealed class CombatDamageEngine
{
    private DeterministicXorShift64 _rng;

    public CombatDamageEngine(ulong seed = 424242UL)
    {
        _rng = new DeterministicXorShift64(seed);
    }

    public CombatResult EvaluateHit(in DamagePacket packet)
    {
        if (packet.IsPerfectParry)
        {
            float reflected = MathF.Max(0.0f, packet.BaseDamage * 0.45f);
            return new CombatResult(0.0f, reflected, false, true);
        }

        float raw = MathF.Max(0.0f, packet.BaseDamage) * MathF.Max(0.1f, packet.WeaponMultiplier);
        bool isCrit = _rng.NextFloat01() < Math.Clamp(packet.CritChance, 0.0f, 1.0f);
        if (isCrit)
        {
            raw *= MathF.Max(1.0f, packet.CritMultiplier);
        }

        float mitigation = Math.Clamp(packet.TargetArmorMitigation, 0.0f, 0.85f);
        float finalDamage = raw * (1.0f - mitigation);
        return new CombatResult(finalDamage, 0.0f, isCrit, false);
    }
}
