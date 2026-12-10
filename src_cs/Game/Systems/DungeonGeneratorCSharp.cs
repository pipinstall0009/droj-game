using System;
using System.Collections.Generic;
using Droj.Framework.Core;
using Godot;

namespace Droj.Game.Systems;

/// <summary>
/// Процедурный C#-генератор секторов/подземелий: разбиение комнат, минимальное остовное дерево (Prim MST)
/// и прокладка L-образных коридоров на плоской сетке байтов.
/// </summary>
public sealed class DungeonGeneratorCSharp
{
    public enum TileKind : byte
    {
        Void = 0,
        Floor = 1,
        Wall = 2,
        Corridor = 3,
        Shrine = 4,
    }

    public readonly struct RoomRect
    {
        public readonly int X;
        public readonly int Y;
        public readonly int W;
        public readonly int H;

        public Vector2I Center => new(X + W / 2, Y + H / 2);

        public RoomRect(int x, int y, int w, int h)
        {
            X = x;
            Y = y;
            W = w;
            H = h;
        }

        public bool Intersects(in RoomRect other, int padding = 2)
        {
            return X - padding < other.X + other.W &&
                   X + W + padding > other.X &&
                   Y - padding < other.Y + other.H &&
                   Y + H + padding > other.Y;
        }
    }

    public int Width { get; }
    public int Height { get; }
    public byte[] Grid { get; }
    public List<RoomRect> Rooms { get; } = new();

    public DungeonGeneratorCSharp(int width = 64, int height = 64)
    {
        Width = Math.Max(width, 24);
        Height = Math.Max(height, 24);
        Grid = new byte[Width * Height];
    }

    public void Generate(ulong seed, int targetRooms = 10)
    {
        Array.Clear(Grid, 0, Grid.Length);
        Rooms.Clear();
        var rng = new DeterministicXorShift64(seed);

        int attempts = targetRooms * 6;
        for (int i = 0; i < attempts && Rooms.Count < targetRooms; i++)
        {
            int rw = rng.NextRange(6, 12);
            int rh = rng.NextRange(6, 12);
            int rx = rng.NextRange(2, Width - rw - 2);
            int ry = rng.NextRange(2, Height - rh - 2);
            var candidate = new RoomRect(rx, ry, rw, rh);

            bool overlaps = false;
            for (int j = 0; j < Rooms.Count; j++)
            {
                if (candidate.Intersects(Rooms[j], 2))
                {
                    overlaps = true;
                    break;
                }
            }
            if (!overlaps)
            {
                Rooms.Add(candidate);
                CarveRoom(candidate);
            }
        }

        ConnectRoomsWithPrimMst();
        BuildPerimeterWalls();
    }

    public byte GetTile(int x, int y)
    {
        if (x < 0 || y < 0 || x >= Width || y >= Height) return (byte)TileKind.Void;
        return Grid[y * Width + x];
    }

    private void CarveRoom(in RoomRect r)
    {
        for (int y = r.Y; y < r.Y + r.H; y++)
        {
            for (int x = r.X; x < r.X + r.W; x++)
            {
                Grid[y * Width + x] = (byte)TileKind.Floor;
            }
        }
        var c = r.Center;
        Grid[c.Y * Width + c.X] = (byte)TileKind.Shrine;
    }

    private void ConnectRoomsWithPrimMst()
    {
        if (Rooms.Count < 2) return;
        var visited = new bool[Rooms.Count];
        visited[0] = true;
        int edges = 0;

        while (edges < Rooms.Count - 1)
        {
            int bestFrom = -1;
            int bestTo = -1;
            int bestDistSq = int.MaxValue;

            for (int i = 0; i < Rooms.Count; i++)
            {
                if (!visited[i]) continue;
                var ci = Rooms[i].Center;
                for (int j = 0; j < Rooms.Count; j++)
                {
                    if (visited[j]) continue;
                    var cj = Rooms[j].Center;
                    int dx = ci.X - cj.X;
                    int dy = ci.Y - cj.Y;
                    int dSq = dx * dx + dy * dy;
                    if (dSq < bestDistSq)
                    {
                        bestDistSq = dSq;
                        bestFrom = i;
                        bestTo = j;
                    }
                }
            }

            if (bestTo == -1) break;
            visited[bestTo] = true;
            CarveCorridor(Rooms[bestFrom].Center, Rooms[bestTo].Center);
            edges++;
        }
    }

    private void CarveCorridor(Vector2I a, Vector2I b)
    {
        int x = a.X;
        int y = a.Y;
        while (x != b.X)
        {
            if (Grid[y * Width + x] == (byte)TileKind.Void)
                Grid[y * Width + x] = (byte)TileKind.Corridor;
            x += x < b.X ? 1 : -1;
        }
        while (y != b.Y)
        {
            if (Grid[y * Width + x] == (byte)TileKind.Void)
                Grid[y * Width + x] = (byte)TileKind.Corridor;
            y += y < b.Y ? 1 : -1;
        }
    }

    private void BuildPerimeterWalls()
    {
        for (int y = 1; y < Height - 1; y++)
        {
            for (int x = 1; x < Width - 1; x++)
            {
                if (Grid[y * Width + x] != (byte)TileKind.Void) continue;
                if (IsAdjacentToWalkable(x, y))
                {
                    Grid[y * Width + x] = (byte)TileKind.Wall;
                }
            }
        }
    }

    private bool IsAdjacentToWalkable(int x, int y)
    {
        for (int dy = -1; dy <= 1; dy++)
        {
            for (int dx = -1; dx <= 1; dx++)
            {
                byte t = Grid[(y + dy) * Width + (x + dx)];
                if (t == (byte)TileKind.Floor || t == (byte)TileKind.Corridor || t == (byte)TileKind.Shrine)
                {
                    return true;
                }
            }
        }
        return false;
    }
}
