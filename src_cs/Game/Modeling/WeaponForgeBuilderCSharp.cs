using System;
using System.Collections.Generic;
using Godot;

namespace Droj.Game.Modeling;

/// <summary>
/// Параметрическая кузница 3D-оружия на C#: двуручные секиры, боевые молоты и рекурсивные луки.
/// </summary>
public static class WeaponForgeBuilderCSharp
{
    public static ArrayMesh BuildNordicBattleAxe(
        float shaftLength,
        Color woodColor,
        Color steelColor,
        Color runeColor,
        StandardMaterial3D? material = null)
    {
        var shaftSpine = new List<Vector3>
        {
            new(0, 0, 0),
            new(0, shaftLength * 0.45f, 0.01f),
            new(0, shaftLength * 0.85f, 0.0f),
            new(0, shaftLength, -0.01f),
        };
        var shaftRadii = new List<float> { 0.032f, 0.026f, 0.034f, 0.042f };
        ArrayMesh shaft = ProceduralSurfaceBuilder.BuildLoftedTube(shaftSpine, shaftRadii, 8, woodColor, new Color(Math.Clamp(woodColor.R * 1.15f, 0.0f, 1.0f), Math.Clamp(woodColor.G * 1.15f, 0.0f, 1.0f), Math.Clamp(woodColor.B * 1.15f, 0.0f, 1.0f), woodColor.A));

        // Изогнутое лезвие топора через SurfaceTool
        var st = new SurfaceTool();
        st.Begin(Mesh.PrimitiveType.Triangles);
        int arcSteps = 7;
        float headY = shaftLength * 0.86f;
        for (int i = 0; i < arcSteps; i++)
        {
            float t0 = (float)i / arcSteps;
            float t1 = (float)(i + 1) / arcSteps;
            float a0 = (t0 - 0.5f) * 1.35f;
            float a1 = (t1 - 0.5f) * 1.35f;

            var inner0 = new Vector3(0.03f, headY + MathF.Sin(a0) * 0.14f, 0.0f);
            var inner1 = new Vector3(0.03f, headY + MathF.Sin(a1) * 0.14f, 0.0f);
            var edge0 = new Vector3(0.32f * MathF.Cos(a0), headY + MathF.Sin(a0) * 0.34f, 0.0f);
            var edge1 = new Vector3(0.32f * MathF.Cos(a1), headY + MathF.Sin(a1) * 0.34f, 0.0f);

            var thickA = new Vector3(0, 0, 0.022f);
            EmitTri(st, inner0 + thickA, inner1 + thickA, edge1, steelColor, runeColor);
            EmitTri(st, inner0 + thickA, edge1, edge0, steelColor, runeColor);
            EmitTri(st, inner1 - thickA, inner0 - thickA, edge0, steelColor, runeColor);
            EmitTri(st, inner1 - thickA, edge0, edge1, steelColor, runeColor);
        }

        st.Index();
        st.GenerateNormals();
        st.GenerateTangents();
        if (material != null) st.SetMaterial(material);
        ArrayMesh head = st.Commit();

        // Объединяем древко и лезвие в один ArrayMesh с двумя поверхностями
        var combined = new ArrayMesh();
        for (int s = 0; s < shaft.GetSurfaceCount(); s++)
        {
            combined.AddSurfaceFromArrays(Mesh.PrimitiveType.Triangles, shaft.SurfaceGetArrays(s));
        }
        for (int s = 0; s < head.GetSurfaceCount(); s++)
        {
            combined.AddSurfaceFromArrays(Mesh.PrimitiveType.Triangles, head.SurfaceGetArrays(s));
        }
        if (material != null)
        {
            for (int s = 0; s < combined.GetSurfaceCount(); s++)
            {
                combined.SurfaceSetMaterial(s, material);
            }
        }
        return combined;
    }

    public static ArrayMesh BuildRecurveBow(float spanHeight, Color hornColor, Color gripColor, StandardMaterial3D? material = null)
    {
        var spine = new List<Vector3>
        {
            new(0, -spanHeight * 0.5f, 0.18f),
            new(0, -spanHeight * 0.32f, 0.04f),
            new(0, -spanHeight * 0.12f, -0.06f),
            new(0, 0, -0.09f),
            new(0, spanHeight * 0.12f, -0.06f),
            new(0, spanHeight * 0.32f, 0.04f),
            new(0, spanHeight * 0.5f, 0.18f),
        };
        var radii = new List<float> { 0.012f, 0.022f, 0.028f, 0.036f, 0.028f, 0.022f, 0.012f };
        return ProceduralSurfaceBuilder.BuildLoftedTube(spine, radii, 7, hornColor, gripColor, material);
    }

    private static void EmitTri(SurfaceTool st, Vector3 a, Vector3 b, Vector3 c, Color baseCol, Color edgeCol)
    {
        st.SetColor(baseCol); st.SetUV(Vector2.Zero); st.AddVertex(a);
        st.SetColor(baseCol); st.SetUV(Vector2.Right); st.AddVertex(b);
        st.SetColor(edgeCol); st.SetUV(Vector2.One); st.AddVertex(c);
    }
}
