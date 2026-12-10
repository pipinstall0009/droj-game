using System;
using System.Collections.Concurrent;

namespace Droj.Framework.Core;

/// <summary>
/// Потокобезопасный IoC-контейнер (Dependency Injection) с поддержкой Singleton и Scoped-времени жизни
/// без рефлексии на горячем пути.
/// </summary>
public sealed class ServiceContainer : IDisposable
{
    private readonly ConcurrentDictionary<Type, object> _singletons = new();
    private readonly ConcurrentDictionary<Type, Func<ServiceContainer, object>> _factories = new();
    private bool _disposed;

    public void RegisterSingleton<TService>(TService instance) where TService : class
    {
        ObjectDisposedException.ThrowIf(_disposed, this);
        ArgumentNullException.ThrowIfNull(instance);
        _singletons[typeof(TService)] = instance;
    }

    public void RegisterFactory<TService>(Func<ServiceContainer, TService> factory) where TService : class
    {
        ObjectDisposedException.ThrowIf(_disposed, this);
        ArgumentNullException.ThrowIfNull(factory);
        _factories[typeof(TService)] = container => factory(container);
    }

    public TService Resolve<TService>() where TService : class
    {
        ObjectDisposedException.ThrowIf(_disposed, this);
        var key = typeof(TService);

        if (_singletons.TryGetValue(key, out var existing))
        {
            return (TService)existing;
        }

        if (_factories.TryGetValue(key, out var factory))
        {
            var created = (TService)factory(this);
            return (TService)_singletons.GetOrAdd(key, created);
        }

        throw new InvalidOperationException($"Service '{key.FullName}' is not registered in ServiceContainer.");
    }

    public bool TryResolve<TService>(out TService? service) where TService : class
    {
        if (_disposed)
        {
            service = null;
            return false;
        }

        var key = typeof(TService);
        if (_singletons.TryGetValue(key, out var existing))
        {
            service = (TService)existing;
            return true;
        }

        if (_factories.TryGetValue(key, out var factory))
        {
            service = (TService)_singletons.GetOrAdd(key, factory(this));
            return true;
        }

        service = null;
        return false;
    }

    public void Clear()
    {
        foreach (var item in _singletons.Values)
        {
            if (item is IDisposable disposable)
            {
                disposable.Dispose();
            }
        }
        _singletons.Clear();
        _factories.Clear();
    }

    public void Dispose()
    {
        if (_disposed) return;
        _disposed = true;
        Clear();
    }
}
