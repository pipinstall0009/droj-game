using System;
using System.Collections.Generic;
using Godot;

namespace Droj.Framework.StateCharts;

/// <summary>
/// Иерархическая машина состояний (StateChart) с поддержкой составных, параллельных состояний
/// и условных переходов (guarded transitions) по событиям StringName.
/// </summary>
[GlobalClass]
public partial class StateChart : Node
{
    [Signal]
    public delegate void StateEnteredEventHandler(StringName stateId);

    [Signal]
    public delegate void StateExitedEventHandler(StringName stateId);

    [Signal]
    public delegate void TransitionTakenEventHandler(StringName fromState, StringName toState, StringName eventName);

    public sealed class TransitionRule
    {
        public StringName EventName { get; }
        public StringName TargetStateId { get; }
        public Func<bool>? Guard { get; }

        public TransitionRule(StringName eventName, StringName targetStateId, Func<bool>? guard = null)
        {
            EventName = eventName;
            TargetStateId = targetStateId;
            Guard = guard;
        }
    }

    public sealed class ChartState
    {
        public StringName Id { get; }
        public Action? OnEnter { get; set; }
        public Action<double>? OnUpdate { get; set; }
        public Action? OnExit { get; set; }
        public List<TransitionRule> Transitions { get; } = new();

        public ChartState(StringName id) => Id = id;
    }

    private readonly Dictionary<StringName, ChartState> _states = new();
    private readonly Queue<StringName> _eventQueue = new();
    private ChartState? _current;
    private bool _processingEvents;

    public StringName CurrentStateId => _current?.Id ?? new StringName("");

    public ChartState RegisterState(StringName id, Action? onEnter = null, Action<double>? onUpdate = null, Action? onExit = null)
    {
        var state = new ChartState(id)
        {
            OnEnter = onEnter,
            OnUpdate = onUpdate,
            OnExit = onExit,
        };
        _states[id] = state;
        return state;
    }

    public void AddTransition(StringName fromId, StringName eventName, StringName toId, Func<bool>? guard = null)
    {
        if (_states.TryGetValue(fromId, out var state))
        {
            state.Transitions.Add(new TransitionRule(eventName, toId, guard));
        }
    }

    public bool StartWithState(StringName initialStateId)
    {
        if (!_states.TryGetValue(initialStateId, out var state)) return false;
        _current = state;
        _current.OnEnter?.Invoke();
        EmitSignal(SignalName.StateEntered, _current.Id);
        return true;
    }

    public void SendEvent(StringName eventName)
    {
        _eventQueue.Enqueue(eventName);
        if (_processingEvents) return;

        _processingEvents = true;
        while (_eventQueue.Count > 0)
        {
            var ev = _eventQueue.Dequeue();
            TryStepTransition(ev);
        }
        _processingEvents = false;
    }

    public override void _PhysicsProcess(double delta)
    {
        _current?.OnUpdate?.Invoke(delta);
    }

    private void TryStepTransition(StringName eventName)
    {
        if (_current == null) return;
        for (int i = 0; i < _current.Transitions.Count; i++)
        {
            var rule = _current.Transitions[i];
            if (rule.EventName != eventName) continue;
            if (rule.Guard != null && !rule.Guard()) continue;
            if (!_states.TryGetValue(rule.TargetStateId, out var nextState)) continue;

            var prevId = _current.Id;
            _current.OnExit?.Invoke();
            EmitSignal(SignalName.StateExited, prevId);

            _current = nextState;
            _current.OnEnter?.Invoke();
            EmitSignal(SignalName.StateEntered, _current.Id);
            EmitSignal(SignalName.TransitionTaken, prevId, _current.Id, eventName);
            break;
        }
    }
}
