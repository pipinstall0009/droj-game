using System;
using System.Collections.Generic;

namespace Droj.Game.Systems;

public interface IPoolable
{
    void OnAcquire();
    void OnRelease();
}

/// <summary>
/// Высокопроизводительный zero-GC пул объектов на базе стека O(1) с предзаполнением и телеметрией.
/// </summary>
public sealed class NativeObjectPool<T> where T : class, IPoolable
{
    private readonly Stack<T> _idle;
    private readonly Func<T> _factory;
    private readonly int _maxCapacity;

    public int ActiveCount { get; private set; }
    public int IdleCount => _idle.Count;
    public int PeakActive { get; private set; }
    public long TotalAcquires { get; private set; }
    public long OverflowAllocations { get; private set; }

    public NativeObjectPool(Func<T> factory, int prewarmCount = 16, int maxCapacity = 512)
    {
        _factory = factory ?? throw new ArgumentNullException(nameof(factory));
        _maxCapacity = Math.Max(prewarmCount, maxCapacity);
        _idle = new Stack<T>(_maxCapacity);

        for (int i = 0; i < prewarmCount; i++)
        {
            var item = _factory();
            item.OnRelease();
            _idle.Push(item);
        }
    }

    public T Acquire()
    {
        TotalAcquires++;
        T instance;
        if (_idle.Count > 0)
        {
            instance = _idle.Pop();
        }
        else
        {
            OverflowAllocations++;
            instance = _factory();
        }

        ActiveCount++;
        if (ActiveCount > PeakActive)
        {
            PeakActive = ActiveCount;
        }
        instance.OnAcquire();
        return instance;
    }

    public void Release(T instance)
    {
        if (instance == null) return;
        instance.OnRelease();
        if (ActiveCount > 0)
        {
            ActiveCount--;
        }
        if (_idle.Count < _maxCapacity)
        {
            _idle.Push(instance);
        }
    }

    public double GetHitRate()
    {
        if (TotalAcquires <= 0) return 1.0;
        return Math.Clamp(1.0 - (double)OverflowAllocations / TotalAcquires, 0.0, 1.0);
    }
}
