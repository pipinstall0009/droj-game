using System;
using System.Collections.Generic;
using Godot;

namespace Droj.Game.Modeling;

/// <summary>
/// Параметрический 3D-генератор высокодетализированных мешей на SurfaceTool:
/// токарные тела вращения (Lathe), протяжённые сплайн-трубки (Loft), скульптурные икосферы и клинки.
/// </summary>
public static class ProceduralSurfaceBuilder
{
    public static ArrayMesh BuildLatheMesh(
        ReadOnlySpan<Vector2> profilePoints,
        int radialSegments,
        Color baseColor,
        Color tipColor,
        StandardMaterial3D? material = null)
    {
        var st = new SurfaceTool();
        st.Begin(Mesh.PrimitiveType.Triangles);

        int segs = Math.Max(radialSegments, 6);
        int rows = profilePoints.Length;
        if (rows < 2) return new ArrayMesh();

        for (int r = 0; r < rows - 1; r++)
        {
            float t0 = (float)r / (rows - 1);
            float t1 = (float)(r + 1) / (rows - 1);
            Color c0 = baseColor.Lerp(tipColor, t0);
            Color c1 = baseColor.Lerp(tipColor, t1);

            Vector2 p0 = profilePoints[r];
            Vector2 p1 = profilePoints[r + 1];

            for (int s = 0; s < segs; s++)
            {
                float a0 = ((float)s / segs) * Mathf.Tau;
                float a1 = ((float)(s + 1) / segs) * Mathf.Tau;
                float u0 = (float)s / segs;
                float u1 = (float)(s + 1) / segs;

                var v00 = new Vector3(MathF.Cos(a0) * p0.X, p0.Y, MathF.Sin(a0) * p0.X);
                var v10 = new Vector3(MathF.Cos(a1) * p0.X, p0.Y, MathF.Sin(a1) * p0.X);
                var v01 = new Vector3(MathF.Cos(a0) * p1.X, p1.Y, MathF.Sin(a0) * p1.X);
                var v11 = new Vector3(MathF.Cos(a1) * p1.X, p1.Y, MathF.Sin(a1) * p1.X);

                AddQuad(st, v00, v10, v11, v01, c0, c0, c1, c1, u0, u1, t0, t1);
            }
        }

        st.Index();
        st.GenerateNormals();
        st.GenerateTangents();
        if (material != null) st.SetMaterial(material);
        return st.Commit();
    }

    public static ArrayMesh BuildLoftedTube(
        IReadOnlyList<Vector3> spinePoints,
        IReadOnlyList<float> radii,
        int radialSegments,
        Color startColor,
        Color endColor,
        StandardMaterial3D? material = null)
    {
        if (spinePoints.Count < 2 || radii.Count < spinePoints.Count) return new ArrayMesh();

        var st = new SurfaceTool();
        st.Begin(Mesh.PrimitiveType.Triangles);
        int segs = Math.Max(radialSegments, 5);
        int rings = spinePoints.Count;

        var ringVerts = new Vector3[rings, segs + 1];
        for (int i = 0; i < rings; i++)
        {
            Vector3 tangent = i == 0
                ? (spinePoints[1] - spinePoints[0]).Normalized()
                : i == rings - 1
                    ? (spinePoints[i] - spinePoints[i - 1]).Normalized()
                    : (spinePoints[i + 1] - spinePoints[i - 1]).Normalized();

            if (tangent.LengthSquared() < 0.0001f) tangent = Vector3.Up;

            Vector3 upRef = MathF.Abs(tangent.Y) > 0.92f ? Vector3.Forward : Vector3.Up;
            Vector3 right = tangent.Cross(upRef).Normalized();
            Vector3 binormal = right.Cross(tangent).Normalized();
            float r = MathF.Max(radii[i], 0.005f);

            for (int s = 0; s <= segs; s++)
            {
                float a = ((float)s / segs) * Mathf.Tau;
                Vector3 offset = (right * MathF.Cos(a) + binormal * MathF.Sin(a)) * r;
                ringVerts[i, s] = spinePoints[i] + offset;
            }
        }

        for (int i = 0; i < rings - 1; i++)
        {
            float t0 = (float)i / (rings - 1);
            float t1 = (float)(i + 1) / (rings - 1);
            Color c0 = startColor.Lerp(endColor, t0);
            Color c1 = startColor.Lerp(endColor, t1);

            for (int s = 0; s < segs; s++)
            {
                float u0 = (float)s / segs;
                float u1 = (float)(s + 1) / segs;
                AddQuad(
                    st,
                    ringVerts[i, s],
                    ringVerts[i, s + 1],
                    ringVerts[i + 1, s + 1],
                    ringVerts[i + 1, s],
                    c0, c0, c1, c1,
                    u0, u1, t0, t1);
            }
        }

        st.Index();
        st.GenerateNormals();
        st.GenerateTangents();
        if (material != null) st.SetMaterial(material);
        return st.Commit();
    }

    private static void AddQuad(
        SurfaceTool st,
        Vector3 v0, Vector3 v1, Vector3 v2, Vector3 v3,
        Color c0, Color c1, Color c2, Color c3,
        float u0, float u1, float t0, float t1)
    {
        st.SetColor(c0); st.SetUV(new Vector2(u0, t0)); st.AddVertex(v0);
        st.SetColor(c1); st.SetUV(new Vector2(u1, t0)); st.AddVertex(v1);
        st.SetColor(c2); st.SetUV(new Vector2(u1, t1)); st.AddVertex(v2);

        st.SetColor(c0); st.SetUV(new Vector2(u0, t0)); st.AddVertex(v0);
        st.SetColor(c2); st.SetUV(new Vector2(u1, t1)); st.AddVertex(v2);
        st.SetColor(c3); st.SetUV(new Vector2(u0, t1)); st.AddVertex(v3);
    }
}
