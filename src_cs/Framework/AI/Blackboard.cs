using System;
using System.Collections.Generic;
using Godot;

namespace Droj.Framework.AI;

/// <summary>
/// Типизированная доска контекста (Blackboard) для обмена данными между узлами дерева поведения
/// с поддержкой унаследованных областей видимости (parent scope).
/// </summary>
public sealed class Blackboard
{
    private readonly Dictionary<StringName, object?> _values = new();
    private readonly Blackboard? _parent;

    public Blackboard(Blackboard? parent = null)
    {
        _parent = parent;
    }

    public void Set<T>(StringName key, T value)
    {
        _values[key] = value;
    }

    public bool TryGet<T>(StringName key, out T? value)
    {
        if (_values.TryGetValue(key, out var raw) && raw is T typed)
        {
            value = typed;
            return true;
        }
        if (_parent != null)
        {
            return _parent.TryGet(key, out value);
        }
        value = default;
        return false;
    }

    public T GetOrDefault<T>(StringName key, T fallback)
    {
        return TryGet<T>(key, out var val) && val != null ? val : fallback;
    }

    public bool Has(StringName key)
    {
        return _values.ContainsKey(key) || (_parent?.Has(key) ?? false);
    }

    public void Remove(StringName key) => _values.Remove(key);

    public void Clear() => _values.Clear();
}
