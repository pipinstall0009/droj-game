using Godot;

namespace Droj.Framework;

/// <summary>
/// Мост межъязыкового взаимодействия C# (.NET 8) -> C++20 GDExtension (DrojNative*).
/// Позволяет C#-системам вызывать нативные C++20 серверы мира, ИИ и телеметрии.
/// </summary>
public static class NativeCppInterop
{
    public static bool IsNativeAvailable()
    {
        return ClassDB.ClassExists("DrojNativeWorldServer")
            && ClassDB.ClassExists("DrojNativeAiDirector")
            && ClassDB.ClassExists("DrojNativeCombatServer");
    }

    public static Godot.Collections.Dictionary QueryThermalAt(Node? nativeWorldServer, Vector3 worldPos)
    {
        if (nativeWorldServer != null && ClassDB.ClassExists("DrojNativeWorldServer"))
        {
            return nativeWorldServer.Call("query_thermal_at", worldPos).AsGodotDictionary();
        }
        return new Godot.Collections.Dictionary
        {
            ["temperature_c"] = -14.0f,
            ["wind_chill_c"] = -17.5f,
            ["snow_depth_m"] = 0.35f,
            ["hypothermia_rate"] = 0.56f
        };
    }

    public static Vector2 SampleAiFlow(Node? nativeAiDirector, Vector3 agentPos, Vector3 fallbackTarget)
    {
        if (nativeAiDirector != null && ClassDB.ClassExists("DrojNativeAiDirector"))
        {
            return nativeAiDirector.Call("sample_flow_direction", agentPos).AsVector2();
        }
        var d = new Vector2(fallbackTarget.X - agentPos.X, fallbackTarget.Z - agentPos.Z);
        return d.LengthSquared() > 0.0001f ? d.Normalized() : Vector2.Zero;
    }

    public static string EvaluateSquadTactic(
        Node? nativeAiDirector,
        float healthRatio,
        float distanceToPlayer,
        float frostLevel,
        int nearbyAllies)
    {
        if (nativeAiDirector != null && ClassDB.ClassExists("DrojNativeAiDirector"))
        {
            return nativeAiDirector.Call("evaluate_squad_tactic", healthRatio, distanceToPlayer, frostLevel, nearbyAllies).AsString();
        }
        if (healthRatio < 0.25f || frostLevel > 0.75f) return "retreat_to_fire";
        if (nearbyAllies >= 2 && distanceToPlayer < 10.0f) return "frost_ambush";
        return "flank";
    }
}
