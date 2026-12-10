#nullable enable
using System;
using System.Collections.Generic;

namespace Droj.Core.Quests;

public enum FactionStandingTier : byte
{
    Hostile = 0,
    Unfriendly = 1,
    Neutral = 2,
    Trusted = 3,
    Exalted = 4
}

/// <summary>
/// C# Faction Standing Matrix (with rival reputation ripple effects) and
/// deterministic seeded radiant contract generator.
/// </summary>
public sealed class RadiantBountyAndFactionCSharp
{
    private readonly Dictionary<string, int> _reputation = new(StringComparer.Ordinal);
    private readonly Dictionary<string, Dictionary<string, float>> _rivalryMatrix = new(StringComparer.Ordinal)
    {
        ["watchmen"] = new Dictionary<string, float>(StringComparer.Ordinal) { ["cinder_cult"] = -0.50f, ["smith_guild"] = 0.15f },
        ["cinder_cult"] = new Dictionary<string, float>(StringComparer.Ordinal) { ["watchmen"] = -0.60f },
        ["smith_guild"] = new Dictionary<string, float>(StringComparer.Ordinal) { ["watchmen"] = 0.10f }
    };

    public void AdjustFactionReputation(string factionId, int delta)
    {
        _reputation[factionId] = Math.Clamp(_reputation.GetValueOrDefault(factionId, 0) + delta, -200, 500);
        if (_rivalryMatrix.TryGetValue(factionId, out var ripples))
        {
            foreach (var kvp in ripples)
            {
                int rippleDelta = (int)MathF.Round(delta * kvp.Value);
                if (rippleDelta != 0)
                {
                    _reputation[kvp.Key] = Math.Clamp(_reputation.GetValueOrDefault(kvp.Key, 0) + rippleDelta, -200, 500);
                }
            }
        }
    }

    public int GetReputation(string factionId) => _reputation.GetValueOrDefault(factionId, 0);

    public FactionStandingTier GetStandingTier(string factionId)
    {
        int rep = GetReputation(factionId);
        if (rep <= -50) return FactionStandingTier.Hostile;
        if (rep < 0) return FactionStandingTier.Unfriendly;
        if (rep < 50) return FactionStandingTier.Neutral;
        if (rep < 150) return FactionStandingTier.Trusted;
        return FactionStandingTier.Exalted;
    }

    public static QuestGraphSpec GenerateSeededContract(ulong seed, int playerLevel, int contractIndex)
    {
        // SplitMix64 deterministic PRNG
        ulong z = seed + (ulong)contractIndex * 0x9E3779B97F4A7C15UL;
        z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9UL;
        z = (z ^ (z >> 27)) * 0x94D049BB133111EBUL;
        z ^= (z >> 31);

        string[] targets = { "ash_stalker", "iron_raider", "rime_warden", "ember_bowman" };
        string target = targets[z % (ulong)targets.Length];
        int count = 3 + (playerLevel / 2) + (int)((z >> 8) % 3UL);

        var spec = new QuestGraphSpec
        {
            Id = $"cs_radiant_{contractIndex}",
            Title = $"Контракт: {target} x{count}",
            StartStageId = "hunt"
        };

        var hunt = new QuestStageSpec { Id = "hunt", Title = "Устранение цели" };
        hunt.Objectives.Add(new QuestObjectiveSpec("kill_target", "kill", target, count));
        hunt.OutgoingEdges.Add(new QuestEdgeSpec("complete"));

        var done = new QuestStageSpec { Id = "complete", Title = "Выполнено", IsTerminalSuccess = true };
        spec.Stages["hunt"] = hunt;
        spec.Stages["complete"] = done;
        return spec;
    }
}
