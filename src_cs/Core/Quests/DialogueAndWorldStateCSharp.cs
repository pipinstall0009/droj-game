#nullable enable
using System;
using System.Collections.Generic;

namespace Droj.Core.Quests;

public sealed record DialogueChoiceSpecCSharp(
    string Id,
    string Text,
    string NextNodeId,
    string? RequiredFlag = null,
    bool RequiredFlagValue = true,
    string? SetFlagName = null,
    bool SetFlagValue = true,
    string? QuestId = null,
    string? QuestBranchChoiceId = null);

public sealed class DialogueNodeSpecCSharp
{
    public string Id { get; init; } = string.Empty;
    public string Speaker { get; init; } = string.Empty;
    public string Line { get; init; } = string.Empty;
    public List<DialogueChoiceSpecCSharp> Choices { get; } = new();
}

public sealed class DialogueGraphSpecCSharp
{
    public string Id { get; init; } = string.Empty;
    public string StartNodeId { get; init; } = string.Empty;
    public Dictionary<string, DialogueNodeSpecCSharp> Nodes { get; } = new(StringComparer.Ordinal);
}

/// <summary>
/// Pure C# Dialogue & World-Flag State Machine coupled directly to QuestDagEngineCSharp.
/// </summary>
public sealed class DialogueAndWorldStateCSharp
{
    private readonly Dictionary<string, DialogueGraphSpecCSharp> _graphs = new(StringComparer.Ordinal);
    private readonly Dictionary<string, bool> _worldFlags = new(StringComparer.Ordinal);
    private DialogueGraphSpecCSharp? _activeGraph;
    private string _currentNodeId = string.Empty;

    public void SetFlag(string flag, bool value) => _worldFlags[flag] = value;
    public bool GetFlag(string flag) => _worldFlags.GetValueOrDefault(flag, false);

    public bool RegisterGraph(DialogueGraphSpecCSharp graph)
    {
        if (string.IsNullOrEmpty(graph.Id) || !graph.Nodes.ContainsKey(graph.StartNodeId))
        {
            return false;
        }
        _graphs[graph.Id] = graph;
        return true;
    }

    public DialogueNodeSpecCSharp? BeginDialogue(string graphId)
    {
        if (!_graphs.TryGetValue(graphId, out var graph))
        {
            return null;
        }
        _activeGraph = graph;
        _currentNodeId = graph.StartNodeId;
        return graph.Nodes.GetValueOrDefault(_currentNodeId);
    }

    public List<DialogueChoiceSpecCSharp> GetAvailableChoices()
    {
        var result = new List<DialogueChoiceSpecCSharp>();
        if (_activeGraph is null || !_activeGraph.Nodes.TryGetValue(_currentNodeId, out var node))
        {
            return result;
        }
        foreach (var ch in node.Choices)
        {
            if (string.IsNullOrEmpty(ch.RequiredFlag) || GetFlag(ch.RequiredFlag) == ch.RequiredFlagValue)
            {
                result.Add(ch);
            }
        }
        return result;
    }

    public DialogueNodeSpecCSharp? SelectChoice(string choiceId, QuestDagEngineCSharp? questEngine = null)
    {
        if (_activeGraph is null || !_activeGraph.Nodes.TryGetValue(_currentNodeId, out var node))
        {
            return null;
        }

        foreach (var ch in node.Choices)
        {
            if (ch.Id != choiceId) continue;
            if (!string.IsNullOrEmpty(ch.RequiredFlag) && GetFlag(ch.RequiredFlag) != ch.RequiredFlagValue)
            {
                return null;
            }
            if (!string.IsNullOrEmpty(ch.SetFlagName))
            {
                SetFlag(ch.SetFlagName, ch.SetFlagValue);
            }
            if (questEngine is not null &&
                !string.IsNullOrEmpty(ch.QuestId) &&
                !string.IsNullOrEmpty(ch.QuestBranchChoiceId))
            {
                questEngine.SelectBranchChoice(ch.QuestId, ch.QuestBranchChoiceId, _worldFlags);
            }

            _currentNodeId = ch.NextNodeId;
            if (string.IsNullOrEmpty(_currentNodeId) || !_activeGraph.Nodes.TryGetValue(_currentNodeId, out var nextNode))
            {
                _activeGraph = null;
                _currentNodeId = string.Empty;
                return null;
            }
            return nextNode;
        }
        return null;
    }
}
