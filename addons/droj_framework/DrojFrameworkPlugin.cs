#if TOOLS
using Godot;

namespace Droj.Addons.Framework;

/// <summary>
/// Редакторский плагин Godot 4.7 .NET, регистрирующий кастомные C#-узлы фреймворка.
/// </summary>
[Tool]
public partial class DrojFrameworkPlugin : EditorPlugin
{
    public override void _EnterTree()
    {
        var btScript = GD.Load<Script>("res://src_cs/Framework/AI/BehaviorTreeRunner.cs");
        var scScript = GD.Load<Script>("res://src_cs/Framework/StateCharts/StateChart.cs");
        if (btScript != null)
        {
            AddCustomType("BehaviorTreeRunner", "Node", btScript, null);
        }
        if (scScript != null)
        {
            AddCustomType("StateChart", "Node", scScript, null);
        }
    }

    public override void _ExitTree()
    {
        RemoveCustomType("BehaviorTreeRunner");
        RemoveCustomType("StateChart");
    }
}
#endif
