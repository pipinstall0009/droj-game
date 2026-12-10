#nullable enable
using Godot;
using System;
using System.Collections.Generic;

namespace Droj.Game.CombatAnim;

/// <summary>
/// Directed Acyclic Graph (DAG) combo tree with 180ms input buffering
/// and explicit animation cancel windows for dodge/deflect/combo chaining.
/// </summary>
public sealed partial class ComboGraphAndInputBufferCSharp : Node
{
    public enum InputKind
    {
        LightAttack = 0,
        HeavyAttack = 1,
        Dodge = 2,
        Deflect = 3
    }

    public enum Phase
    {
        Idle = 0,
        Startup = 1,
        Active = 2,
        Recovery = 3
    }

    public sealed record ComboNode(
        int Id,
        string AnimState,
        float StartupSec,
        float ActiveSec,
        float RecoverySec,
        float CancelStartSec,
        float StaminaCost,
        float DamageMult,
        int NextLightId,
        int NextHeavyId,
        bool AllowDodgeCancel);

    private sealed class BufferedInput
    {
        public InputKind Kind;
        public float Ttl;
    }

    private readonly Dictionary<int, ComboNode> _nodes = new();
    private readonly List<BufferedInput> _buffer = new(8);

    public int CurrentNodeId { get; private set; }
    public Phase CurrentPhase { get; private set; } = Phase.Idle;
    public bool IsHitboxActive => CurrentPhase == Phase.Active;
    private float _nodeElapsed;

    public event Action<ComboNode>? ComboNodeStarted;

    public override void _Ready()
    {
        BuildDefaultNordicSwordDag();
    }

    public void BuildDefaultNordicSwordDag()
    {
        _nodes.Clear();
        RegisterNode(new ComboNode(1, "slash_light_1", 0.12f, 0.10f, 0.22f, 0.24f, 12.0f, 1.00f, 2, 10, true));
        RegisterNode(new ComboNode(2, "slash_light_2", 0.11f, 0.10f, 0.24f, 0.23f, 12.0f, 1.15f, 3, 11, true));
        RegisterNode(new ComboNode(3, "slash_light_3_finisher", 0.16f, 0.14f, 0.34f, 0.38f, 18.0f, 1.45f, 0, 0, true));
        RegisterNode(new ComboNode(10, "heavy_overhead_cleave", 0.28f, 0.14f, 0.38f, 0.48f, 26.0f, 1.85f, 0, 11, true));
        RegisterNode(new ComboNode(11, "heavy_pommel_thrust", 0.22f, 0.12f, 0.32f, 0.40f, 22.0f, 1.65f, 0, 0, true));
        RegisterNode(new ComboNode(20, "dodge_roll", 0.04f, 0.28f, 0.12f, 0.34f, 16.0f, 0.0f, 1, 10, false));
    }

    public void RegisterNode(ComboNode node)
    {
        _nodes[node.Id] = node;
    }

    public void QueueInput(InputKind kind, float ttlSec = 0.18f)
    {
        _buffer.Add(new BufferedInput { Kind = kind, Ttl = Math.Clamp(ttlSec, 0.04f, 0.40f) });
    }

    public bool IsInCancelWindow()
    {
        if (CurrentNodeId == 0 || !_nodes.TryGetValue(CurrentNodeId, out ComboNode? node))
        {
            return true;
        }
        return _nodeElapsed >= node.CancelStartSec;
    }

    public void Step(float delta, ref float stamina)
    {
        float dt = Math.Clamp(delta, 0.0f, 0.05f);
        for (int i = _buffer.Count - 1; i >= 0; i--)
        {
            _buffer[i].Ttl -= dt;
            if (_buffer[i].Ttl <= 0.0f) _buffer.RemoveAt(i);
        }

        if (CurrentNodeId == 0)
        {
            TryConsumeBuffer(ref stamina);
            return;
        }

        _nodeElapsed += dt;
        if (!_nodes.TryGetValue(CurrentNodeId, out ComboNode? node))
        {
            CurrentNodeId = 0;
            CurrentPhase = Phase.Idle;
            return;
        }

        float activeEnd = node.StartupSec + node.ActiveSec;
        float total = activeEnd + node.RecoverySec;

        if (_nodeElapsed < node.StartupSec) CurrentPhase = Phase.Startup;
        else if (_nodeElapsed < activeEnd) CurrentPhase = Phase.Active;
        else if (_nodeElapsed < total) CurrentPhase = Phase.Recovery;
        else
        {
            CurrentNodeId = 0;
            CurrentPhase = Phase.Idle;
            _nodeElapsed = 0.0f;
            TryConsumeBuffer(ref stamina);
            return;
        }

        if (IsInCancelWindow())
        {
            TryConsumeBuffer(ref stamina);
        }
    }

    private bool TryConsumeBuffer(ref float stamina)
    {
        if (_buffer.Count == 0) return false;
        _nodes.TryGetValue(CurrentNodeId, out ComboNode? curr);

        for (int i = 0; i < _buffer.Count; i++)
        {
            InputKind kind = _buffer[i].Kind;
            int nextId = 0;
            if (kind == InputKind.Dodge && (curr is null || curr.AllowDodgeCancel)) nextId = 20;
            else if (kind == InputKind.LightAttack) nextId = curr is not null ? curr.NextLightId : 1;
            else if (kind == InputKind.HeavyAttack) nextId = curr is not null ? curr.NextHeavyId : 10;

            if (nextId != 0 && _nodes.TryGetValue(nextId, out ComboNode? nextNode) && stamina >= nextNode.StaminaCost)
            {
                stamina -= nextNode.StaminaCost;
                CurrentNodeId = nextNode.Id;
                CurrentPhase = Phase.Startup;
                _nodeElapsed = 0.0f;
                _buffer.RemoveAt(i);
                ComboNodeStarted?.Invoke(nextNode);
                return true;
            }
        }
        return false;
    }
}
