using System;
using System.Buffers;
using Droj.Framework.Core;
using Droj.Game.Systems;
using Godot;

namespace Droj.Game.Interop;

/// <summary>
/// Мост межъязыкового взаимодействия (Cross-Language Scripting) между GDScript и C# (.NET 8).
/// Позволяет GDScript-сценам вызывать высокопроизводительные C#-движки (SpatialGrid, CombatDamageEngine, DungeonGenerator).
/// </summary>
[GlobalClass]
public partial class DrojBridgeNode : Node
{
    public ServiceContainer Services { get; } = new();
    public TypedEventBus NativeEvents { get; } = new();

    private CombatDamageEngine _combatEngine = new(424242UL);
    private readonly NativeSpatialGrid _spatialGrid = new(12.0f);
    private readonly DungeonGeneratorCSharp _dungeonGen = new(64, 64);

    public override void _Ready()
    {
        Services.RegisterSingleton(NativeEvents);
        Services.RegisterSingleton(_combatEngine);
        Services.RegisterSingleton(_spatialGrid);
        Services.RegisterSingleton(_dungeonGen);
    }

    public override void _ExitTree()
    {
        Services.Dispose();
    }

    public void ConfigureSeed(long seed)
    {
        _combatEngine = new CombatDamageEngine((ulong)Math.Max(1L, seed));
        Services.RegisterSingleton(_combatEngine);
    }

    public Godot.Collections.Dictionary EvaluateHit(
        float baseDamage,
        float weaponMult,
        float critChance,
        float critMult,
        float armorMitigation,
        bool isPerfectParry)
    {
        var packet = new DamagePacket(baseDamage, weaponMult, critChance, critMult, armorMitigation, isPerfectParry);
        var result = _combatEngine.EvaluateHit(in packet);
        return new Godot.Collections.Dictionary
        {
            { "damage", result.FinalDamage },
            { "reflected", result.ReflectedDamage },
            { "is_crit", result.IsCritical },
            { "stagger", result.AttackerStaggered },
        };
    }

    public void UpsertEntity(int entityId, float x, float z) => _spatialGrid.Upsert(entityId, x, z);

    public void RemoveEntity(int entityId) => _spatialGrid.Remove(entityId);

    public Godot.Collections.Array<int> QueryRadius(float x, float z, float radius)
    {
        var result = new Godot.Collections.Array<int>();
        int[] rented = _spatialGrid.QueryRadiusPooled(x, z, radius, out int count);
        try
        {
            for (int i = 0; i < count; i++)
            {
                result.Add(rented[i]);
            }
        }
        finally
        {
            ArrayPool<int>.Shared.Return(rented);
        }
        return result;
    }

    public int GenerateDungeonLayout(long seed, int roomCount)
    {
        _dungeonGen.Generate((ulong)Math.Max(1L, seed), roomCount);
        return _dungeonGen.Rooms.Count;
    }
}
