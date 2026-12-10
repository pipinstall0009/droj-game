namespace Droj.Framework.AI;

/// <summary>
/// Состояние выполнения узла дерева поведения (Behavior Tree).
/// </summary>
public enum BtStatus
{
    Fresh = 0,
    Running = 1,
    Success = 2,
    Failure = 3,
}
