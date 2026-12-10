using System;
using Godot;

namespace Droj.Game.Modeling;

/// <summary>
/// Параметрическая кузница скандинавских архитектурных и боевых пропов на C#:
/// выпуклые щиты с умбоном, рунические обелиски, подвесные фонари и резные коньки крыш.
/// </summary>
public static class NordicPropForgeCSharp
{
    public static ArrayMesh BuildRoundVikingShield(
        float radius,
        float domeDepth,
        int segments,
        Color woodColor,
        Color rimIronColor,
        Color umboColor,
        StandardMaterial3D? material = null)
    {
        var st = new SurfaceTool();
        st.Begin(Mesh.PrimitiveType.Triangles);

        int segs = Math.Max(12, segments);
        float umboRadius = radius * 0.24f;
        float rimInner = radius * 0.88f;

        // Внешний обод, деревянное полотно и центральный металлический умбон
        for (int s = 0; s < segs; s++)
        {
            float a0 = ((float)s / segs) * Mathf.Tau;
            float a1 = ((float)(s + 1) / segs) * Mathf.Tau;

            Vector3 dir0 = new(MathF.Cos(a0), MathF.Sin(a0), 0.0f);
            Vector3 dir1 = new(MathF.Cos(a1), MathF.Sin(a1), 0.0f);

            // Умбон (конический купол в центре)
            var tip = new Vector3(0.0f, 0.0f, domeDepth + 0.09f);
            var u0 = dir0 * umboRadius + new Vector3(0.0f, 0.0f, domeDepth * 0.65f);
            var u1 = dir1 * umboRadius + new Vector3(0.0f, 0.0f, domeDepth * 0.65f);

            AddTri(st, tip, u1, u0, umboColor.Lightened(0.18f), umboColor, umboColor);

            // Деревянное поле щита
            var w0 = dir0 * rimInner + new Vector3(0.0f, 0.0f, domeDepth * 0.15f);
            var w1 = dir1 * rimInner + new Vector3(0.0f, 0.0f, domeDepth * 0.15f);
            Color plankShade = (s % 2 == 0) ? woodColor : woodColor.Darkened(0.08f);
            AddQuad(st, u0, u1, w1, w0, plankShade, plankShade, plankShade.Darkened(0.05f), plankShade.Darkened(0.05f));

            // Железная окантовка по краю
            var r0 = dir0 * radius + new Vector3(0.0f, 0.0f, 0.02f);
            var r1 = dir1 * radius + new Vector3(0.0f, 0.0f, 0.02f);
            AddQuad(st, w0, w1, r1, r0, rimIronColor, rimIronColor, rimIronColor.Darkened(0.15f), rimIronColor.Darkened(0.15f));

            // Толщина борта и тыльная сторона
            var b0 = dir0 * radius + new Vector3(0.0f, 0.0f, -0.04f);
            var b1 = dir1 * radius + new Vector3(0.0f, 0.0f, -0.04f);
            AddQuad(st, r0, r1, b1, b0, rimIronColor.Darkened(0.25f), rimIronColor.Darkened(0.25f), rimIronColor.Darkened(0.35f), rimIronColor.Darkened(0.35f));
        }

        st.Index();
        st.GenerateNormals();
        st.GenerateTangents();
        if (material != null) st.SetMaterial(material);
        return st.Commit();
    }

    public static ArrayMesh BuildRunicObelisk(
        float baseWidth,
        float height,
        Color stoneDark,
        Color stoneFrost,
        StandardMaterial3D? material = null)
    {
        var st = new SurfaceTool();
        st.Begin(Mesh.PrimitiveType.Triangles);

        const int sides = 4;
        float[] heights = { 0.0f, height * 0.14f, height * 0.82f, height };
        float[] widths = { baseWidth, baseWidth * 0.82f, baseWidth * 0.56f, 0.03f };
        Color[] cols = { stoneDark, stoneDark.Lerp(stoneFrost, 0.25f), stoneDark.Lerp(stoneFrost, 0.65f), stoneFrost };

        for (int tier = 0; tier < heights.Length - 1; tier++)
        {
            float y0 = heights[tier];
            float y1 = heights[tier + 1];
            float r0 = widths[tier];
            float r1 = widths[tier + 1];

            for (int s = 0; s < sides; s++)
            {
                float a0 = ((float)s / sides) * Mathf.Tau + Mathf.Pi * 0.25f;
                float a1 = ((float)(s + 1) / sides) * Mathf.Tau + Mathf.Pi * 0.25f;

                var p00 = new Vector3(MathF.Cos(a0) * r0, y0, MathF.Sin(a0) * r0);
                var p10 = new Vector3(MathF.Cos(a1) * r0, y0, MathF.Sin(a1) * r0);
                var p11 = new Vector3(MathF.Cos(a1) * r1, y1, MathF.Sin(a1) * r1);
                var p01 = new Vector3(MathF.Cos(a0) * r1, y1, MathF.Sin(a0) * r1);

                AddQuad(st, p00, p10, p11, p01, cols[tier], cols[tier], cols[tier + 1], cols[tier + 1]);
            }
        }

        st.Index();
        st.GenerateNormals();
        st.GenerateTangents();
        if (material != null) st.SetMaterial(material);
        return st.Commit();
    }

    public static ArrayMesh BuildDragonGableFinial(
        float length,
        float height,
        Color timberDark,
        Color frostHighlight,
        StandardMaterial3D? material = null)
    {
        Vector3[] spine =
        {
            new(0.0f, 0.0f, 0.0f),
            new(0.0f, height * 0.35f, -length * 0.35f),
            new(0.0f, height * 0.78f, -length * 0.65f),
            new(0.0f, height, -length * 0.45f),
            new(0.0f, height * 0.88f, -length * 0.92f)
        };
        float[] radii = { 0.14f, 0.11f, 0.09f, 0.06f, 0.02f };

        return ProceduralSurfaceBuilder.BuildLoftedTube(spine, radii, 8, timberDark, frostHighlight, material);
    }

    private static void AddTri(SurfaceTool st, Vector3 a, Vector3 b, Vector3 c, Color ca, Color cb, Color cc)
    {
        st.SetColor(ca); st.SetUV(new Vector2(0.5f, 0.0f)); st.AddVertex(a);
        st.SetColor(cb); st.SetUV(new Vector2(1.0f, 1.0f)); st.AddVertex(b);
        st.SetColor(cc); st.SetUV(new Vector2(0.0f, 1.0f)); st.AddVertex(c);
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
