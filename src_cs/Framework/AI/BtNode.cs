using System;
using System.Collections.Generic;
using Godot;

namespace Droj.Framework.AI;

/// <summary>
/// Базовый узел дерева поведения (Behavior Tree) с жизненным циклом Enter / Tick / Exit / Abort.
/// </summary>
public abstract class BtNode
{
    public string Name { get; }
    public BtStatus Status { get; protected set; } = BtStatus.Fresh;

    protected BtNode(string name)
    {
        Name = name;
    }

    public BtStatus Execute(double delta, Node agent, Blackboard blackboard)
    {
        if (Status != BtStatus.Running)
        {
            OnEnter(agent, blackboard);
        }

        Status = OnTick(delta, agent, blackboard);

        if (Status != BtStatus.Running)
        {
            OnExit(agent, blackboard);
        }
        return Status;
    }

    public virtual void Abort(Node agent, Blackboard blackboard)
    {
        if (Status == BtStatus.Running)
        {
            OnExit(agent, blackboard);
        }
        Status = BtStatus.Fresh;
    }

    protected virtual void OnEnter(Node agent, Blackboard blackboard) { }
    protected abstract BtStatus OnTick(double delta, Node agent, Blackboard blackboard);
    protected virtual void OnExit(Node agent, Blackboard blackboard) { }
}

/// <summary>
/// Последовательность (AND): выполняет дочерние узлы по порядку до первого Failure или Running.
/// </summary>
public sealed class BtSequence : BtNode
{
    private readonly List<BtNode> _children;
    private int _activeIndex;

    public BtSequence(string name, params BtNode[] children) : base(name)
    {
        _children = new List<BtNode>(children);
    }

    protected override void OnEnter(Node agent, Blackboard blackboard) => _activeIndex = 0;

    protected override BtStatus OnTick(double delta, Node agent, Blackboard blackboard)
    {
        while (_activeIndex < _children.Count)
        {
            var status = _children[_activeIndex].Execute(delta, agent, blackboard);
            if (status == BtStatus.Running)
            {
                return BtStatus.Running;
            }
            if (status == BtStatus.Failure)
            {
                return BtStatus.Failure;
            }
            _activeIndex++;
        }
        return BtStatus.Success;
    }

    public override void Abort(Node agent, Blackboard blackboard)
    {
        if (_activeIndex < _children.Count)
        {
            _children[_activeIndex].Abort(agent, blackboard);
        }
        _activeIndex = 0;
        base.Abort(agent, blackboard);
    }
}

/// <summary>
/// Селектор (OR / Fallback): выполняет дочерние узлы до первого Success или Running.
/// </summary>
public sealed class BtSelector : BtNode
{
    private readonly List<BtNode> _children;
    private int _activeIndex;

    public BtSelector(string name, params BtNode[] children) : base(name)
    {
        _children = new List<BtNode>(children);
    }

    protected override void OnEnter(Node agent, Blackboard blackboard) => _activeIndex = 0;

    protected override BtStatus OnTick(double delta, Node agent, Blackboard blackboard)
    {
        while (_activeIndex < _children.Count)
        {
            var status = _children[_activeIndex].Execute(delta, agent, blackboard);
            if (status == BtStatus.Running)
            {
                return BtStatus.Running;
            }
            if (status == BtStatus.Success)
            {
                return BtStatus.Success;
            }
            _activeIndex++;
        }
        return BtStatus.Failure;
    }

    public override void Abort(Node agent, Blackboard blackboard)
    {
        if (_activeIndex < _children.Count)
        {
            _children[_activeIndex].Abort(agent, blackboard);
        }
        _activeIndex = 0;
        base.Abort(agent, blackboard);
    }
}

/// <summary>
/// Параллельный композитор: тикает все ветки одновременно до достижения порога успехов/провалов.
/// </summary>
public sealed class BtParallel : BtNode
{
    private readonly List<BtNode> _children;
    private readonly int _requiredSuccesses;

    public BtParallel(string name, int requiredSuccesses, params BtNode[] children) : base(name)
    {
        _children = new List<BtNode>(children);
        _requiredSuccesses = Math.Clamp(requiredSuccesses, 1, Math.Max(1, _children.Count));
    }

    protected override BtStatus OnTick(double delta, Node agent, Blackboard blackboard)
    {
        int successes = 0;
        int failures = 0;
        int maxAllowedFailures = _children.Count - _requiredSuccesses;

        for (int i = 0; i < _children.Count; i++)
        {
            var st = _children[i].Execute(delta, agent, blackboard);
            if (st == BtStatus.Success) successes++;
            else if (st == BtStatus.Failure) failures++;
        }

        if (successes >= _requiredSuccesses) return BtStatus.Success;
        if (failures > maxAllowedFailures) return BtStatus.Failure;
        return BtStatus.Running;
    }

    public override void Abort(Node agent, Blackboard blackboard)
    {
        for (int i = 0; i < _children.Count; i++)
        {
            _children[i].Abort(agent, blackboard);
        }
        base.Abort(agent, blackboard);
    }
}

/// <summary>
/// Декоратор инверсии результата дочернего узла.
/// </summary>
public sealed class BtInverter : BtNode
{
    private readonly BtNode _child;

    public BtInverter(string name, BtNode child) : base(name) => _child = child;

    protected override BtStatus OnTick(double delta, Node agent, Blackboard blackboard)
    {
        var st = _child.Execute(delta, agent, blackboard);
        return st switch
        {
            BtStatus.Success => BtStatus.Failure,
            BtStatus.Failure => BtStatus.Success,
            _ => BtStatus.Running,
        };
    }

    public override void Abort(Node agent, Blackboard blackboard)
    {
        _child.Abort(agent, blackboard);
        base.Abort(agent, blackboard);
    }
}

/// <summary>
/// Декоратор перезарядки: блокирует повторный запуск дочернего узла на заданное время после успеха.
/// </summary>
public sealed class BtCooldown : BtNode
{
    private readonly BtNode _child;
    private readonly double _cooldownSec;
    private double _nextAllowedTime;
    private double _elapsed;

    public BtCooldown(string name, double cooldownSec, BtNode child) : base(name)
    {
        _cooldownSec = Math.Max(0.0, cooldownSec);
        _child = child;
    }

    protected override BtStatus OnTick(double delta, Node agent, Blackboard blackboard)
    {
        _elapsed += delta;
        if (_elapsed < _nextAllowedTime)
        {
            return BtStatus.Failure;
        }
        var st = _child.Execute(delta, agent, blackboard);
        if (st == BtStatus.Success)
        {
            _nextAllowedTime = _elapsed + _cooldownSec;
        }
        return st;
    }

    public override void Abort(Node agent, Blackboard blackboard)
    {
        _child.Abort(agent, blackboard);
        base.Abort(agent, blackboard);
    }
}

/// <summary>
/// Лист-условие на базе делегата без аллокаций.
/// </summary>
public sealed class BtConditionLeaf : BtNode
{
    private readonly Func<Node, Blackboard, bool> _predicate;

    public BtConditionLeaf(string name, Func<Node, Blackboard, bool> predicate) : base(name)
    {
        _predicate = predicate ?? throw new ArgumentNullException(nameof(predicate));
    }

    protected override BtStatus OnTick(double delta, Node agent, Blackboard blackboard)
    {
        return _predicate(agent, blackboard) ? BtStatus.Success : BtStatus.Failure;
    }
}

/// <summary>
/// Лист-действие на базе делегата.
/// </summary>
public sealed class BtActionLeaf : BtNode
{
    private readonly Func<double, Node, Blackboard, BtStatus> _action;

    public BtActionLeaf(string name, Func<double, Node, Blackboard, BtStatus> action) : base(name)
    {
        _action = action ?? throw new ArgumentNullException(nameof(action));
    }

    protected override BtStatus OnTick(double delta, Node agent, Blackboard blackboard)
    {
        return _action(delta, agent, blackboard);
    }
}
