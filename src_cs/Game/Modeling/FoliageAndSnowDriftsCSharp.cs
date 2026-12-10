using System;
using System.Collections.Generic;
using Droj.Framework.Core;
using Godot;

namespace Droj.Game.Modeling;

/// <summary>
/// C#-генератор заснеженной растительности и скульптурных снежных сугробов
/// с запеканием весов ветровой раскачки в UV.y для вершинных шейдеров.
/// </summary>
public static class FoliageAndSnowDriftsCSharp
{
    public static ArrayMesh BuildWindBentPine(
        float height,
        int tiers,
        ulong seed,
        Color barkColor,
        Color needleColor,
        Color snowColor,
        StandardMaterial3D? material = null)
    {
        var rng = new DeterministicXorShift64(seed);
        var trunkSpine = new List<Vector3>();
        var trunkRadii = new List<float>();

        int segs = 5;
        float leanX = rng.NextRangeFloat(-0.18f, 0.18f);
        float leanZ = rng.NextRangeFloat(-0.18f, 0.18f);
        for (int i = 0; i <= segs; i++)
        {
            float t = (float)i / segs;
            trunkSpine.Add(new Vector3(leanX * t * t, t * height * 0.88f, leanZ * t * t));
            trunkRadii.Add(Mathf.Lerp(0.24f, 0.04f, t));
        }

        ArrayMesh trunk = ProceduralSurfaceBuilder.BuildLoftedTube(trunkSpine, trunkRadii, 6, barkColor.Darkened(0.2f), barkColor);

        var st = new SurfaceTool();
        st.Begin(Mesh.PrimitiveType.Triangles);
        int tierCount = Math.Max(tiers, 3);

        for (int tier = 0; tier < tierCount; tier++)
        {
            float tt = (float)tier / (tierCount - 1);
            float baseY = Mathf.Lerp(height * 0.24f, height * 0.86f, tt);
            float tierRadius = Mathf.Lerp(height * 0.36f, height * 0.10f, tt);
            float tierHeight = Mathf.Lerp(height * 0.30f, height * 0.18f, tt);
            var center = new Vector3(leanX * tt * tt, baseY, leanZ * tt * tt);

            int fronds = 7;
            for (int f = 0; f < fronds; f++)
            {
                float a0 = ((float)f / fronds) * Mathf.Tau + tier * 0.45f;
                float a1 = ((float)(f + 1) / fronds) * Mathf.Tau + tier * 0.45f;
                Vector3 apex = center + new Vector3(0, tierHeight, 0);
                Vector3 p0 = center + new Vector3(MathF.Cos(a0) * tierRadius, -0.18f, MathF.Sin(a0) * tierRadius);
                Vector3 p1 = center + new Vector3(MathF.Cos(a1) * tierRadius, -0.18f, MathF.Sin(a1) * tierRadius);

                Color topCol = needleColor.Lerp(snowColor, 0.65f + tt * 0.25f);
                st.SetColor(topCol); st.SetUV(new Vector2(0.5f, tt)); st.AddVertex(apex);
                st.SetColor(needleColor); st.SetUV(new Vector2(0.0f, tt * 0.8f)); st.AddVertex(p0);
                st.SetColor(needleColor); st.SetUV(new Vector2(1.0f, tt * 0.8f)); st.AddVertex(p1);
            }
        }

        st.Index();
        st.GenerateNormals();
        st.GenerateTangents();
        ArrayMesh crown = st.Commit();

        var combined = new ArrayMesh();
        for (int s = 0; s < trunk.GetSurfaceCount(); s++)
        {
            combined.AddSurfaceFromArrays(Mesh.PrimitiveType.Triangles, trunk.SurfaceGetArrays(s));
        }
        for (int s = 0; s < crown.GetSurfaceCount(); s++)
        {
            combined.AddSurfaceFromArrays(Mesh.PrimitiveType.Triangles, crown.SurfaceGetArrays(s));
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
}
