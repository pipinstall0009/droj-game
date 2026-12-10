using System;
using System.Collections.Generic;
using Droj.Framework.Core;
using Godot;

namespace Droj.Game.Modeling;

/// <summary>
/// Скульптор органических валунов, айсбергов и ледяных глыб на базе подразделённой икосферы
/// с детерминированным 3D-шумом и запеканием Ambient Occlusion в цвета вершин.
/// </summary>
public static class IcosphereSculptor
{
    private const float Phi = 1.61803398875f;

    public static ArrayMesh BuildSculptedBoulder(
        float radius,
        int subdivisions,
        ulong seed,
        float roughnessAmp,
        Color creviceColor,
        Color ridgeColor,
        StandardMaterial3D? material = null)
    {
        var vertices = new List<Vector3>(64);
        var triangles = new List<(int A, int B, int C)>(128);
        CreateBaseIcosahedron(vertices, triangles);

        int subs = Math.Clamp(subdivisions, 0, 3);
        var midpointCache = new Dictionary<long, int>();

        for (int s = 0; s < subs; s++)
        {
            var nextTris = new List<(int A, int B, int C)>(triangles.Count * 4);
            for (int t = 0; t < triangles.Count; t++)
            {
                var (a, b, c) = triangles[t];
                int ab = GetOrCreateMidpoint(a, b, vertices, midpointCache);
                int bc = GetOrCreateMidpoint(b, c, vertices, midpointCache);
                int ca = GetOrCreateMidpoint(c, a, vertices, midpointCache);

                nextTris.Add((a, ab, ca));
                nextTris.Add((b, bc, ab));
                nextTris.Add((c, ca, bc));
                nextTris.Add((ab, bc, ca));
            }
            triangles = nextTris;
        }

        // Детерминированное смещение вершин и вычисление высоты для AO-цвета
        var displaced = new Vector3[vertices.Count];
        var dispFactors = new float[vertices.Count];
        for (int i = 0; i < vertices.Count; i++)
        {
            Vector3 dir = vertices[i].Normalized();
            float n = SampleFbm3D(dir * 2.2f, seed);
            float factor = 1.0f + n * roughnessAmp;
            dispFactors[i] = Math.Clamp(0.5f + n * 0.8f, 0.0f, 1.0f);
            displaced[i] = dir * (radius * factor);
        }

        var st = new SurfaceTool();
        st.Begin(Mesh.PrimitiveType.Triangles);
        for (int t = 0; t < triangles.Count; t++)
        {
            var (a, b, c) = triangles[t];
            AddVert(st, displaced[a], creviceColor.Lerp(ridgeColor, dispFactors[a]));
            AddVert(st, displaced[b], creviceColor.Lerp(ridgeColor, dispFactors[b]));
            AddVert(st, displaced[c], creviceColor.Lerp(ridgeColor, dispFactors[c]));
        }

        st.Index();
        st.GenerateNormals();
        st.GenerateTangents();
        if (material != null) st.SetMaterial(material);
        return st.Commit();
    }

    private static void AddVert(SurfaceTool st, Vector3 pos, Color col)
    {
        st.SetColor(col);
        st.SetUV(new Vector2(pos.X * 0.5f + 0.5f, pos.Y * 0.5f + 0.5f));
        st.AddVertex(pos);
    }

    private static void CreateBaseIcosahedron(List<Vector3> verts, List<(int, int, int)> tris)
    {
        verts.AddRange(new[]
        {
            new Vector3(-1, Phi, 0).Normalized(), new Vector3(1, Phi, 0).Normalized(),
            new Vector3(-1, -Phi, 0).Normalized(), new Vector3(1, -Phi, 0).Normalized(),
            new Vector3(0, -1, Phi).Normalized(), new Vector3(0, 1, Phi).Normalized(),
            new Vector3(0, -1, -Phi).Normalized(), new Vector3(0, 1, -Phi).Normalized(),
            new Vector3(Phi, 0, -1).Normalized(), new Vector3(Phi, 0, 1).Normalized(),
            new Vector3(-Phi, 0, -1).Normalized(), new Vector3(-Phi, 0, 1).Normalized(),
        });

        tris.AddRange(new[]
        {
            (0,11,5), (0,5,1), (0,1,7), (0,7,10), (0,10,11),
            (1,5,9), (5,11,4), (11,10,2), (10,7,6), (7,1,8),
            (3,9,4), (3,4,2), (3,2,6), (3,6,8), (3,8,9),
            (4,9,5), (2,4,11), (6,2,10), (8,6,7), (9,8,1),
        });
    }

    private static int GetOrCreateMidpoint(int i1, int i2, List<Vector3> verts, Dictionary<long, int> cache)
    {
        long key = i1 < i2 ? ((long)i1 << 32) | (uint)i2 : ((long)i2 << 32) | (uint)i1;
        if (cache.TryGetValue(key, out int idx)) return idx;
        Vector3 mid = ((verts[i1] + verts[i2]) * 0.5f).Normalized();
        idx = verts.Count;
        verts.Add(mid);
        cache[key] = idx;
        return idx;
    }

    private static float SampleFbm3D(Vector3 p, ulong seed)
    {
        float sum = 0.0f;
        float amp = 0.5f;
        float freq = 1.0f;
        for (int o = 0; o < 3; o++)
        {
            sum += amp * (MathF.Sin(p.X * freq + seed * 0.17f) * MathF.Cos(p.Y * freq + 1.3f) * MathF.Sin(p.Z * freq + 2.7f));
            freq *= 2.05f;
            amp *= 0.5f;
        }
        return sum;
    }
}
