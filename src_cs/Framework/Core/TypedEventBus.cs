using System;
using System.Collections.Generic;

namespace Droj.Framework.Core;

/// <summary>
/// Строго типизированная шина событий с поддержкой struct-сообщений без аллокаций на упаковку (boxing).
/// </summary>
public sealed class TypedEventBus
{
    private interface IChannel
    {
        void Clear();
    }

    private sealed class Channel<TEvent> : IChannel where TEvent : struct
    {
        private readonly List<Action<TEvent>> _handlers = new(8);
        private readonly List<Action<TEvent>> _snapshot = new(8);

        public IDisposable Subscribe(Action<TEvent> handler)
        {
            ArgumentNullException.ThrowIfNull(handler);
            if (!_handlers.Contains(handler))
            {
                _handlers.Add(handler);
            }
            return new Subscription(this, handler);
        }

        public void Publish(in TEvent evt)
        {
            if (_handlers.Count == 0) return;
            _snapshot.Clear();
            _snapshot.AddRange(_handlers);
            for (int i = 0; i < _snapshot.Count; i++)
            {
                _snapshot[i](evt);
            }
        }

        public void Unsubscribe(Action<TEvent> handler)
        {
            _handlers.Remove(handler);
        }

        public void Clear() => _handlers.Clear();

        private sealed class Subscription : IDisposable
        {
            private Channel<TEvent>? _channel;
            private Action<TEvent>? _handler;

            public Subscription(Channel<TEvent> channel, Action<TEvent> handler)
            {
                _channel = channel;
                _handler = handler;
            }

            public void Dispose()
            {
                if (_channel != null && _handler != null)
                {
                    _channel.Unsubscribe(_handler);
                }
                _channel = null;
                _handler = null;
            }
        }
    }

    private readonly Dictionary<Type, IChannel> _channels = new();

    public IDisposable Subscribe<TEvent>(Action<TEvent> handler) where TEvent : struct
    {
        var type = typeof(TEvent);
        if (!_channels.TryGetValue(type, out var ch))
        {
            ch = new Channel<TEvent>();
            _channels[type] = ch;
        }
        return ((Channel<TEvent>)ch).Subscribe(handler);
    }

    public void Publish<TEvent>(in TEvent evt) where TEvent : struct
    {
        if (_channels.TryGetValue(typeof(TEvent), out var ch))
        {
            ((Channel<TEvent>)ch).Publish(in evt);
        }
    }

    public void ClearAll()
    {
        foreach (var ch in _channels.Values)
        {
            ch.Clear();
        }
        _channels.Clear();
    }
}
