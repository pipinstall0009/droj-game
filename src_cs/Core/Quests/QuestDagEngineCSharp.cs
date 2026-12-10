#nullable enable
using System;
using System.Collections.Generic;

namespace Droj.Core.Quests;

public enum QuestStatusCSharp : byte
{
    Locked = 0,
    Available = 1,
    Active = 2,
    Completed = 3,
    Failed = 4
}

public sealed record QuestObjectiveSpec(
    string Id,
    string Kind,
    string TargetId,
    int RequiredCount,
    bool Optional = false);

public sealed record QuestEdgeSpec(
    string TargetStageId,
    string ChoiceId = "",
    string? RequiredFlag = null);

public sealed class QuestStageSpec
{
    public string Id { get; init; } = string.Empty;
    public string Title { get; init; } = string.Empty;
    public List<QuestObjectiveSpec> Objectives { get; } = new();
    public List<QuestEdgeSpec> OutgoingEdges { get; } = new();
    public bool IsTerminalSuccess { get; init; }
    public bool IsTerminalFail { get; init; }
}

public sealed class QuestGraphSpec
{
    public string Id { get; init; } = string.Empty;
    public string Title { get; init; } = string.Empty;
    public string StartStageId { get; init; } = string.Empty;
    public List<string> Prerequisites { get; } = new();
    public Dictionary<string, QuestStageSpec> Stages { get; } = new(StringComparer.Ordinal);
}

public sealed class QuestRuntimeSnapshot
{
    public string QuestId { get; init; } = string.Empty;
    public QuestStatusCSharp Status { get; set; } = QuestStatusCSharp.Available;
    public string CurrentStageId { get; set; } = string.Empty;
    public Dictionary<string, int> ObjectiveProgress { get; } = new(StringComparer.Ordinal);
    public List<string> ChosenBranches { get; } = new();
}

/// <summary>
/// Pure C# DAG Quest Engine with Kahn topological cycle validation,
/// event-driven objective advancement, and branch choice locking.
/// </summary>
public sealed class QuestDagEngineCSharp
{
    private readonly Dictionary<string, QuestGraphSpec> _defs = new(StringComparer.Ordinal);
    private readonly Dictionary<string, QuestRuntimeSnapshot> _states = new(StringComparer.Ordinal);

    public bool RegisterQuest(QuestGraphSpec spec)
    {
        if (string.IsNullOrEmpty(spec.Id) || !spec.Stages.ContainsKey(spec.StartStageId))
        {
            return false;
        }
        if (!ValidateAcyclic(spec))
        {
            return false;
        }
        _defs[spec.Id] = spec;
        _states[spec.Id] = new QuestRuntimeSnapshot
        {
            QuestId = spec.Id,
            Status = ArePrerequisitesMet(spec) ? QuestStatusCSharp.Available : QuestStatusCSharp.Locked
        };
        return true;
    }

    public static bool ValidateAcyclic(QuestGraphSpec spec)
    {
        var inDegree = new Dictionary<string, int>(spec.Stages.Count, StringComparer.Ordinal);
        foreach (string id in spec.Stages.Keys)
        {
            inDegree[id] = 0;
        }
        foreach (var stage in spec.Stages.Values)
        {
            foreach (var edge in stage.OutgoingEdges)
            {
                if (!spec.Stages.ContainsKey(edge.TargetStageId))
                {
                    return false;
                }
                inDegree[edge.TargetStageId]++;
            }
        }

        var queue = new Queue<string>();
        foreach (var kvp in inDegree)
        {
            if (kvp.Value == 0)
            {
                queue.Enqueue(kvp.Key);
            }
        }

        int visited = 0;
        while (queue.Count > 0)
        {
            string curr = queue.Dequeue();
            visited++;
            foreach (var edge in spec.Stages[curr].OutgoingEdges)
            {
                inDegree[edge.TargetStageId]--;
                if (inDegree[edge.TargetStageId] == 0)
                {
                    queue.Enqueue(edge.TargetStageId);
                }
            }
        }
        return visited == spec.Stages.Count;
    }

    public bool StartQuest(string questId)
    {
        if (!_defs.TryGetValue(questId, out var spec) || !_states.TryGetValue(questId, out var state))
        {
            return false;
        }
        if (state.Status == QuestStatusCSharp.Active || state.Status == QuestStatusCSharp.Completed || !ArePrerequisitesMet(spec))
        {
            return false;
        }
        state.Status = QuestStatusCSharp.Active;
        state.CurrentStageId = spec.StartStageId;
        state.ObjectiveProgress.Clear();
        InitStageObjectives(spec.Stages[state.CurrentStageId], state);
        return true;
    }

    public bool RecordObjectiveProgress(string questId, string kind, string targetId, int amount = 1)
    {
        if (!_defs.TryGetValue(questId, out var spec) || !_states.TryGetValue(questId, out var state))
        {
            return false;
        }
        if (state.Status != QuestStatusCSharp.Active || !spec.Stages.TryGetValue(state.CurrentStageId, out var stage))
        {
            return false;
        }

        bool changed = false;
        foreach (var obj in stage.Objectives)
        {
            if (obj.Kind == kind && (obj.TargetId == targetId || obj.TargetId == "*"))
            {
                int prev = state.ObjectiveProgress.GetValueOrDefault(obj.Id, 0);
                int next = Math.Min(obj.RequiredCount, prev + Math.Max(1, amount));
                if (next != prev)
                {
                    state.ObjectiveProgress[obj.Id] = next;
                    changed = true;
                }
            }
        }

        if (changed && IsStageMandatoryComplete(stage, state))
        {
            if (stage.IsTerminalSuccess)
            {
                CompleteQuest(state);
            }
            else if (stage.OutgoingEdges.Count == 1 && string.IsNullOrEmpty(stage.OutgoingEdges[0].ChoiceId))
            {
                TransitionTo(spec, state, stage.OutgoingEdges[0].TargetStageId);
            }
        }
        return changed;
    }

    public bool SelectBranchChoice(string questId, string choiceId, IReadOnlyDictionary<string, bool>? flags = null)
    {
        if (!_defs.TryGetValue(questId, out var spec) || !_states.TryGetValue(questId, out var state))
        {
            return false;
        }
        if (state.Status != QuestStatusCSharp.Active || !spec.Stages.TryGetValue(state.CurrentStageId, out var stage))
        {
            return false;
        }
        if (!IsStageMandatoryComplete(stage, state))
        {
            return false;
        }

        foreach (var edge in stage.OutgoingEdges)
        {
            if (edge.ChoiceId == choiceId)
            {
                if (!string.IsNullOrEmpty(edge.RequiredFlag) &&
                    (flags is null || !flags.GetValueOrDefault(edge.RequiredFlag, false)))
                {
                    return false;
                }
                state.ChosenBranches.Add(choiceId);
                TransitionTo(spec, state, edge.TargetStageId);
                return true;
            }
        }
        return false;
    }

    public QuestRuntimeSnapshot? GetState(string questId) =>
        _states.GetValueOrDefault(questId);

    private bool ArePrerequisitesMet(QuestGraphSpec spec)
    {
        foreach (string req in spec.Prerequisites)
        {
            if (!_states.TryGetValue(req, out var reqSt) || reqSt.Status != QuestStatusCSharp.Completed)
            {
                return false;
            }
        }
        return true;
    }

    private static void InitStageObjectives(QuestStageSpec stage, QuestRuntimeSnapshot state)
    {
        foreach (var obj in stage.Objectives)
        {
            state.ObjectiveProgress[obj.Id] = 0;
        }
    }

    private static bool IsStageMandatoryComplete(QuestStageSpec stage, QuestRuntimeSnapshot state)
    {
        foreach (var obj in stage.Objectives)
        {
            if (!obj.Optional && state.ObjectiveProgress.GetValueOrDefault(obj.Id, 0) < obj.RequiredCount)
            {
                return false;
            }
        }
        return true;
    }

    private void TransitionTo(QuestGraphSpec spec, QuestRuntimeSnapshot state, string nextStageId)
    {
        if (!spec.Stages.TryGetValue(nextStageId, out var next))
        {
            return;
        }
        state.CurrentStageId = nextStageId;
        state.ObjectiveProgress.Clear();
        InitStageObjectives(next, state);
        if (next.IsTerminalSuccess)
        {
            CompleteQuest(state);
        }
        else if (next.IsTerminalFail)
        {
            state.Status = QuestStatusCSharp.Failed;
        }
    }

    private void CompleteQuest(QuestRuntimeSnapshot state)
    {
        state.Status = QuestStatusCSharp.Completed;
        foreach (var kvp in _defs)
        {
            if (_states[kvp.Key].Status == QuestStatusCSharp.Locked && ArePrerequisitesMet(kvp.Value))
            {
                _states[kvp.Key].Status = QuestStatusCSharp.Available;
            }
        }
    }
}
