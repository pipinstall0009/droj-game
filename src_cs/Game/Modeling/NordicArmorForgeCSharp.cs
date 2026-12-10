using System;
using Godot;

namespace Droj.Game.Modeling;

/// <summary>
/// Параметрическая кузница доспехов и шлемов северян на C#:
/// чешуйчатые кирасы, рогатые шлемы ярлов, наплечники с рёбрами жёсткости и рунические поножи.
/// </summary>
public static class NordicArmorForgeCSharp
{
    public static ArrayMesh BuildScaledCuirass(
        float waistRadius,
        float chestRadius,
        float height,
        int scalesPerRow,
        Color darkSteel,
        Color frostTrim,
        StandardMaterial3D? material = null)
    {
        var st = new SurfaceTool();
        st.Begin(Mesh.PrimitiveType.Triangles);

        const int rows = 6;
        int segs = Math.Max(8, scalesPerRow);

        for (int r = 0; r < rows; r++)
        {
            float t0 = (float)r / rows;
            float t1 = (float)(r + 1) / rows;
            float y0 = t0 * height;
            float y1 = t1 * height;

            float rad0 = Mathf.Lerp(waistRadius, chestRadius, MathF.Sin(t0 * Mathf.Pi * 0.72f));
            float rad1 = Mathf.Lerp(waistRadius, chestRadius, MathF.Sin(t1 * Mathf.Pi * 0.72f));

            Color c0 = darkSteel.Lerp(frostTrim, t0 * 0.65f);
            Color c1 = darkSteel.Lerp(frostTrim, t1 * 0.65f);

            for (int s = 0; s < segs; s++)
            {
                float phase = (r % 2 == 0) ? 0.0f : (0.5f / segs) * Mathf.Tau;
                float a0 = ((float)s / segs) * Mathf.Tau + phase;
                float a1 = ((float)(s + 1) / segs) * Mathf.Tau + phase;
                float amid = 0.5f * (a0 + a1);

                // Выпуклое ребро чешуйки
                float scaleFlare = 1.045f;
                var v00 = new Vector3(MathF.Cos(a0) * rad0, y0, MathF.Sin(a0) * rad0 * 0.78f);
                var v10 = new Vector3(MathF.Cos(a1) * rad0, y0, MathF.Sin(a1) * rad0 * 0.78f);
                var v01 = new Vector3(MathF.Cos(a0) * rad1, y1, MathF.Sin(a0) * rad1 * 0.78f);
                var v11 = new Vector3(MathF.Cos(a1) * rad1, y1, MathF.Sin(a1) * rad1 * 0.78f);
                var apex = new Vector3(MathF.Cos(amid) * rad0 * scaleFlare, y0 - 0.025f, MathF.Sin(amid) * rad0 * 0.78f * scaleFlare);

                AddTri(st, v00, v10, apex, c0, c0, c1);
                AddQuad(st, v00, v10, v11, v01, c0, c0, c1, c1);
            }
        }

        st.Index();
        st.GenerateNormals();
        st.GenerateTangents();
        if (material != null) st.SetMaterial(material);
        return st.Commit();
    }

    public static ArrayMesh BuildJarlHornedHelm(
        float radius,
        float height,
        Color ironDark,
        Color hornIvory,
        Color frostTrim,
        StandardMaterial3D? material = null)
    {
        var st = new SurfaceTool();
        st.Begin(Mesh.PrimitiveType.Triangles);

        const int segs = 12;
        const int rings = 5;
        for (int r = 0; r < rings; r++)
        {
            float t0 = (float)r / rings;
            float t1 = (float)(r + 1) / rings;
            float y0 = t0 * height;
            float y1 = t1 * height;
            float rad0 = radius * MathF.Cos(t0 * Mathf.Pi * 0.48f);
            float rad1 = radius * MathF.Cos(t1 * Mathf.Pi * 0.48f);

            Color c0 = ironDark.Lerp(frostTrim, t0 * 0.7f);
            Color c1 = ironDark.Lerp(frostTrim, t1 * 0.7f);

            for (int s = 0; s < segs; s++)
            {
                float a0 = ((float)s / segs) * Mathf.Tau;
                float a1 = ((float)(s + 1) / segs) * Mathf.Tau;
                var p00 = new Vector3(MathF.Cos(a0) * rad0, y0, MathF.Sin(a0) * rad0 * 1.12f);
                var p10 = new Vector3(MathF.Cos(a1) * rad0, y0, MathF.Sin(a1) * rad0 * 1.12f);
                var p01 = new Vector3(MathF.Cos(a0) * rad1, y1, MathF.Sin(a0) * rad1 * 1.12f);
                var p11 = new Vector3(MathF.Cos(a1) * rad1, y1, MathF.Sin(a1) * rad1 * 1.12f);
                AddQuad(st, p00, p10, p11, p01, c0, c0, c1, c1);
            }
        }

        // Изогнутые рога по бокам
        for (int side = -1; side <= 1; side += 2)
        {
            Vector3[] hornPts =
            {
                new(side * radius * 0.85f, height * 0.55f, 0.0f),
                new(side * radius * 1.45f, height * 0.78f, -0.04f),
                new(side * radius * 1.72f, height * 1.18f, -0.10f),
                new(side * radius * 1.48f, height * 1.52f, -0.16f)
            };
            float[] hornRadii = { radius * 0.24f, radius * 0.18f, radius * 0.11f, radius * 0.025f };
            AppendTube(st, hornPts, hornRadii, 7, ironDark, hornIvory);
        }

        st.Index();
        st.GenerateNormals();
        st.GenerateTangents();
        if (material != null) st.SetMaterial(material);
        return st.Commit();
    }

    private static void AppendTube(
        SurfaceTool st,
        ReadOnlySpan<Vector3> spine,
        ReadOnlySpan<float> radii,
        int segs,
        Color baseCol,
        Color tipCol)
    {
        for (int i = 0; i < spine.Length - 1; i++)
        {
            float t0 = (float)i / (spine.Length - 1);
            float t1 = (float)(i + 1) / (spine.Length - 1);
            Color c0 = baseCol.Lerp(tipCol, t0);
            Color c1 = baseCol.Lerp(tipCol, t1);

            Vector3 dir = (spine[i + 1] - spine[i]).Normalized();
            Vector3 up = Mathf.Abs(dir.Dot(Vector3.Up)) > 0.95f ? Vector3.Right : Vector3.Up;
            Vector3 right = dir.Cross(up).Normalized();
            Vector3 localUp = right.Cross(dir).Normalized();

            for (int s = 0; s < segs; s++)
            {
                float a0 = ((float)s / segs) * Mathf.Tau;
                float a1 = ((float)(s + 1) / segs) * Mathf.Tau;
                Vector3 off0 = right * MathF.Cos(a0) + localUp * MathF.Sin(a0);
                Vector3 off1 = right * MathF.Cos(a1) + localUp * MathF.Sin(a1);

                AddQuad(
                    st,
                    spine[i] + off0 * radii[i],
                    spine[i] + off1 * radii[i],
                    spine[i + 1] + off1 * radii[i + 1],
                    spine[i + 1] + off0 * radii[i + 1],
                    c0, c0, c1, c1
                );
            }
        }
    }

    private static void AddTri(SurfaceTool st, Vector3 a, Vector3 b, Vector3 c, Color ca, Color cb, Color cc)
    {
        st.SetColor(ca); st.SetUV(new Vector2(0.0f, 0.0f)); st.AddVertex(a);
        st.SetColor(cb); st.SetUV(new Vector2(1.0f, 0.0f)); st.AddVertex(b);
        st.SetColor(cc); st.SetUV(new Vector2(0.5f, 1.0f)); st.AddVertex(c);
    }

    private static void AddQuad(
        SurfaceTool st,
        Vector3 a, Vector3 b, Vector3 c, Vector3 d,
        Color ca, Color cb, Color cc, Color cd)
    {
        st.SetColor(ca); st.SetUV(new Vector2(0.0f, 0.0f)); st.AddVertex(a);
        st.SetColor(cb); st.SetUV(new Vector2(1.0f, 0.0f)); st.AddVertex(b);
        st.SetColor(cc); st.SetUV(new Vector2(1.0f, 1.0f)); st.AddVertex(c);

        st.SetColor(ca); st.SetUV(new Vector2(0.0f, 0.0f)); st.AddVertex(a);
        st.SetColor(cc); st.SetUV(new Vector2(1.0f, 1.0f)); st.AddVertex(c);
        st.SetColor(cd); st.SetUV(new Vector2(0.0f, 1.0f)); st.AddVertex(d);
    }
}
