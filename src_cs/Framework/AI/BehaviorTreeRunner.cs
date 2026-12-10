using Godot;

namespace Droj.Framework.AI;

/// <summary>
/// Godot-узел запуска дерева поведения (BehaviorTreeRunner) с настраиваемой частотой тика и пресетами ИИ.
/// </summary>
[GlobalClass]
public partial class BehaviorTreeRunner : Node
{
    [Signal]
    public delegate void TreeTickedEventHandler(int status);

    [Export]
    public float TickIntervalSec { get; set; } = 0.1f;

    [Export]
    public bool AutoStart { get; set; } = true;

    public Blackboard Context { get; } = new();
    private BtNode? _root;
    private double _accum;
    private bool _active;

    public override void _Ready()
    {
        _active = AutoStart;
    }

    public void SetRoot(BtNode root)
    {
        var agent = GetParent() ?? this;
        _root?.Abort(agent, Context);
        _root = root;
    }

    public void SetActive(bool active)
    {
        if (!active && _active)
        {
            _root?.Abort(GetParent() ?? this, Context);
        }
        _active = active;
    }

    /// <summary>
    /// Устанавливает встроенное тактическое дерево врага (преследование / флангирование / атака / отступление).
    /// </summary>
    public void BuildDefaultCombatTree(float aggroRange, float attackRange)
    {
        var checkTarget = new BtConditionLeaf("HasTarget", (_, bb) => bb.Has("target_pos"));
        var inAttackRange = new BtConditionLeaf("InAttackRange", (_, bb) =>
            bb.GetOrDefault("dist_to_target", 999.0f) <= attackRange);
        var inAggroRange = new BtConditionLeaf("InAggroRange", (_, bb) =>
            bb.GetOrDefault("dist_to_target", 999.0f) <= aggroRange);

        var attackAction = new BtCooldown("AttackCooldown", 1.15, new BtActionLeaf("ExecuteAttack", (_, _, bb) =>
        {
            bb.Set("wants_attack", true);
            return BtStatus.Success;
        }));

        var chaseAction = new BtActionLeaf("ChaseTarget", (_, _, bb) =>
        {
            bb.Set("wants_chase", true);
            return BtStatus.Running;
        });

        var idleAction = new BtActionLeaf("PatrolOrIdle", (_, _, bb) =>
        {
            bb.Set("wants_chase", false);
            bb.Set("wants_attack", false);
            return BtStatus.Success;
        });

        var root = new BtSelector("CombatRoot",
            new BtSequence("AttackSeq", checkTarget, inAttackRange, attackAction),
            new BtSequence("ChaseSeq", checkTarget, inAggroRange, chaseAction),
            idleAction
        );
        SetRoot(root);
    }

    public override void _PhysicsProcess(double delta)
    {
        if (!_active || _root == null) return;
        _accum += delta;
        if (_accum < TickIntervalSec) return;

        double stepDelta = _accum;
        _accum = 0.0;
        var agent = GetParent() ?? this;
        var status = _root.Execute(stepDelta, agent, Context);
        EmitSignal(SignalName.TreeTicked, (int)status);
    }
}
