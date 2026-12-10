using System;
using System.Buffers;
using System.Collections.Generic;
using System.Numerics;

namespace Droj.Game.Systems;

/// <summary>
/// Кэш-дружественная пространственная хеш-сетка 2D XZ на структурах и ArrayPool<int>
/// для запросов ближайших врагов/объектов без GC-аллокаций.
/// </summary>
public sealed class NativeSpatialGrid
{
    private readonly struct CellKey : IEquatable<CellKey>
    {
        public readonly int X;
        public readonly int Z;

        public CellKey(int x, int z)
        {
            X = x;
            Z = z;
        }

        public bool Equals(CellKey other) => X == other.X && Z == other.Z;
        public override bool Equals(object? obj) => obj is CellKey other && Equals(other);
        public override int GetHashCode() => HashCode.Combine(X, Z);
    }

    private readonly float _invCellSize;
    private readonly Dictionary<CellKey, List<int>> _buckets = new(128);
    private readonly Dictionary<int, (CellKey Cell, Vector2 Pos)> _entities = new(256);

    public NativeSpatialGrid(float cellSize = 12.0f)
    {
        _invCellSize = 1.0f / MathF.Max(cellSize, 1.0f);
    }

    public int Count => _entities.Count;

    public void Clear()
    {
        _buckets.Clear();
        _entities.Clear();
    }

    public void Upsert(int entityId, float x, float z)
    {
        if (entityId <= 0) return;
        var pos = new Vector2(x, z);
        var newKey = ToCell(x, z);

        if (_entities.TryGetValue(entityId, out var prev))
        {
            if (!prev.Cell.Equals(newKey))
            {
                RemoveFromBucket(prev.Cell, entityId);
                AddToBucket(newKey, entityId);
            }
            _entities[entityId] = (newKey, pos);
        }
        else
        {
            AddToBucket(newKey, entityId);
            _entities[entityId] = (newKey, pos);
        }
    }

    public void Remove(int entityId)
    {
        if (!_entities.TryGetValue(entityId, out var prev)) return;
        RemoveFromBucket(prev.Cell, entityId);
        _entities.Remove(entityId);
    }

    /// <summary>
    /// Записывает ID сущностей в радиусе в переданный буфер Span<int> и возвращает количество найденных.
    /// Ноль управляемых аллокаций.
    /// </summary>
    public int QueryRadiusNonAlloc(float centerX, float centerZ, float radius, Span<int> outputBuffer)
    {
        float r = MathF.Max(radius, 0.0f);
        float rSq = r * r;
        var center = new Vector2(centerX, centerZ);
        var minCell = ToCell(centerX - r, centerZ - r);
        var maxCell = ToCell(centerX + r, centerZ + r);

        int written = 0;
        for (int cx = minCell.X; cx <= maxCell.X; cx++)
        {
            for (int cz = minCell.Z; cz <= maxCell.Z; cz++)
            {
                if (!_buckets.TryGetValue(new CellKey(cx, cz), out var list)) continue;
                for (int i = 0; i < list.Count; i++)
                {
                    int eid = list[i];
                    if (_entities.TryGetValue(eid, out var entry) && Vector2.DistanceSquared(center, entry.Pos) <= rSq)
                    {
                        if (written >= outputBuffer.Length) return written;
                        outputBuffer[written++] = eid;
                    }
                }
            }
        }
        return written;
    }

    public int[] QueryRadiusPooled(float centerX, float centerZ, float radius, out int count)
    {
        int[] rented = ArrayPool<int>.Shared.Rent(Math.Max(32, _entities.Count));
        count = QueryRadiusNonAlloc(centerX, centerZ, radius, rented.AsSpan());
        return rented;
    }

    private CellKey ToCell(float x, float z) => new((int)MathF.Floor(x * _invCellSize), (int)MathF.Floor(z * _invCellSize));

    private void AddToBucket(CellKey key, int entityId)
    {
        if (!_buckets.TryGetValue(key, out var list))
        {
            list = new List<int>(8);
            _buckets[key] = list;
        }
        if (!list.Contains(entityId)) list.Add(entityId);
    }

    private void RemoveFromBucket(CellKey key, int entityId)
    {
        if (!_buckets.TryGetValue(key, out var list)) return;
        list.Remove(entityId);
        if (list.Count == 0) _buckets.Remove(key);
    }
}
