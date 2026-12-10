using System;
using System.Collections.Generic;
using Godot;

namespace Droj.Game.Modeling;

/// <summary>
/// Процедурный генератор скелетных мешей существ и панцирной брони босса на C#
/// с заполнением массивов BoneIndex / BoneWeight (4 кости на вершину) для Godot ArrayMesh.
/// </summary>
public static class CreatureSkeletonMeshGenerator
{
    public readonly struct BoneRingSpec
    {
        public Vector3 Center { get; }
        public float RadiusX { get; }
        public float RadiusY { get; }
        public int PrimaryBone { get; }
        public int SecondaryBone { get; }
        public float SecondaryWeight { get; }
        public Color RingColor { get; }

        public BoneRingSpec(
            Vector3 center,
            float radiusX,
            float radiusY,
            int primaryBone,
            int secondaryBone,
            float secondaryWeight,
            Color ringColor)
        {
            Center = center;
            RadiusX = radiusX;
            RadiusY = radiusY;
            PrimaryBone = primaryBone;
            SecondaryBone = secondaryBone;
            SecondaryWeight = Mathf.Clamp(secondaryWeight, 0.0f, 1.0f);
            RingColor = ringColor;
        }
    }

    public static ArrayMesh BuildSkinnedTubeMesh(
        ReadOnlySpan<BoneRingSpec> rings,
        int radialSegments,
        StandardMaterial3D? material = null)
    {
        if (rings.Length < 2) return new ArrayMesh();
        int segs = Math.Max(6, radialSegments);

        var vertices = new List<Vector3>();
        var normals = new List<Vector3>();
        var uvs = new List<Vector2>();
        var colors = new List<Color>();
        var boneIndices = new List<int>();
        var boneWeights = new List<float>();
        var indices = new List<int>();

        for (int r = 0; r < rings.Length; r++)
        {
            BoneRingSpec spec = rings[r];
            Vector3 forward = ComputeRingForward(rings, r);
            Vector3 up = Vector3.Up;
            if (Mathf.Abs(forward.Dot(up)) > 0.96f) up = Vector3.Right;
            Vector3 right = forward.Cross(up).Normalized();
            Vector3 localUp = right.Cross(forward).Normalized();

            float vCoord = (float)r / (rings.Length - 1);
            float wPrimary = 1.0f - spec.SecondaryWeight;
            float wSecondary = spec.SecondaryWeight;

            for (int s = 0; s <= segs; s++)
            {
                float angle = ((float)s / segs) * Mathf.Tau;
                float cosA = MathF.Cos(angle);
                float sinA = MathF.Sin(angle);

                Vector3 radialDir = (right * (cosA * spec.RadiusX)) + (localUp * (sinA * spec.RadiusY));
                Vector3 pos = spec.Center + radialDir;
                Vector3 nrm = radialDir.LengthSquared() > 1e-8f ? radialDir.Normalized() : localUp;

                vertices.Add(pos);
                normals.Add(nrm);
                uvs.Add(new Vector2((float)s / segs, vCoord));
                colors.Add(spec.RingColor);

                boneIndices.Add(spec.PrimaryBone);
                boneIndices.Add(spec.SecondaryBone);
                boneIndices.Add(0);
                boneIndices.Add(0);

                boneWeights.Add(wPrimary);
                boneWeights.Add(wSecondary);
                boneWeights.Add(0.0f);
                boneWeights.Add(0.0f);
            }
        }

        int stride = segs + 1;
        for (int r = 0; r < rings.Length - 1; r++)
        {
            for (int s = 0; s < segs; s++)
            {
                int i00 = r * stride + s;
                int i10 = r * stride + s + 1;
                int i01 = (r + 1) * stride + s;
                int i11 = (r + 1) * stride + s + 1;

                indices.Add(i00);
                indices.Add(i10);
                indices.Add(i11);

                indices.Add(i00);
                indices.Add(i11);
                indices.Add(i01);
            }
        }

        var arrays = new Godot.Collections.Array();
        arrays.Resize((int)Mesh.ArrayType.Max);
        arrays[(int)Mesh.ArrayType.Vertex] = vertices.ToArray();
        arrays[(int)Mesh.ArrayType.Normal] = normals.ToArray();
        arrays[(int)Mesh.ArrayType.TexUV] = uvs.ToArray();
        arrays[(int)Mesh.ArrayType.Color] = colors.ToArray();
        arrays[(int)Mesh.ArrayType.Bones] = boneIndices.ToArray();
        arrays[(int)Mesh.ArrayType.Weights] = boneWeights.ToArray();
        arrays[(int)Mesh.ArrayType.Index] = indices.ToArray();

        var mesh = new ArrayMesh();
        mesh.AddSurfaceFromArrays(Mesh.PrimitiveType.Triangles, arrays);
        if (material != null)
        {
            mesh.SurfaceSetMaterial(0, material);
        }
        return mesh;
    }

    public static ArrayMesh BuildQuadrupedBodySkinned(
        Color furDark,
        Color furMid,
        Color frostTrim,
        StandardMaterial3D? material = null)
    {
        // Кости: 0=Pelvis, 1=Spine, 2=Chest, 3=Neck, 4=Head
        BoneRingSpec[] rings =
        {
            new(new Vector3(0.0f, 0.56f, 0.58f), 0.14f, 0.16f, 0, 1, 0.15f, furDark),
            new(new Vector3(0.0f, 0.61f, 0.36f), 0.21f, 0.24f, 0, 1, 0.35f, furDark),
            new(new Vector3(0.0f, 0.63f, 0.10f), 0.23f, 0.27f, 1, 2, 0.30f, furMid),
            new(new Vector3(0.0f, 0.68f, -0.18f), 0.27f, 0.31f, 2, 1, 0.25f, furMid),
            new(new Vector3(0.0f, 0.72f, -0.42f), 0.24f, 0.26f, 2, 3, 0.45f, frostTrim),
            new(new Vector3(0.0f, 0.78f, -0.62f), 0.17f, 0.19f, 3, 4, 0.40f, frostTrim),
            new(new Vector3(0.0f, 0.79f, -0.82f), 0.13f, 0.13f, 4, 3, 0.15f, furMid),
            new(new Vector3(0.0f, 0.75f, -1.02f), 0.06f, 0.07f, 4, 3, 0.05f, furDark)
        };

        return BuildSkinnedTubeMesh(rings, 12, material);
    }

    public static ArrayMesh BuildBossCarapacePlate(
        float width,
        float height,
        float curvatureDepth,
        int ribs,
        Color baseSteel,
        Color frostEdge,
        StandardMaterial3D? material = null)
    {
        var st = new SurfaceTool();
        st.Begin(Mesh.PrimitiveType.Triangles);

        int rows = Math.Max(3, ribs);
        int cols = 8;

        for (int r = 0; r < rows - 1; r++)
        {
            float v0 = (float)r / (rows - 1);
            float v1 = (float)(r + 1) / (rows - 1);
            float y0 = (v0 - 0.5f) * height;
            float y1 = (v1 - 0.5f) * height;

            float ridge0 = MathF.Sin(v0 * Mathf.Pi * rows) * 0.035f;
            float ridge1 = MathF.Sin(v1 * Mathf.Pi * rows) * 0.035f;

            for (int c = 0; c < cols; c++)
            {
                float u0 = (float)c / cols;
                float u1 = (float)(c + 1) / cols;
                float x0 = (u0 - 0.5f) * width;
                float x1 = (u1 - 0.5f) * width;

                float arch0 = MathF.Cos((u0 - 0.5f) * Mathf.Pi) * curvatureDepth + ridge0;
                float arch1 = MathF.Cos((u1 - 0.5f) * Mathf.Pi) * curvatureDepth + ridge0;
                float arch2 = MathF.Cos((u1 - 0.5f) * Mathf.Pi) * curvatureDepth + ridge1;
                float arch3 = MathF.Cos((u0 - 0.5f) * Mathf.Pi) * curvatureDepth + ridge1;

                var p00 = new Vector3(x0, y0, -arch0);
                var p10 = new Vector3(x1, y0, -arch1);
                var p11 = new Vector3(x1, y1, -arch2);
                var p01 = new Vector3(x0, y1, -arch3);

                Color c0 = baseSteel.Lerp(frostEdge, MathF.Abs(u0 - 0.5f) * 1.8f);
                Color c1 = baseSteel.Lerp(frostEdge, MathF.Abs(u1 - 0.5f) * 1.8f);

                AddQuad(st, p00, p10, p11, p01, c0, c1, c1, c0, u0, u1, v0, v1);
            }
        }

        st.Index();
        st.GenerateNormals();
        st.GenerateTangents();
        if (material != null) st.SetMaterial(material);
        return st.Commit();
    }

    private static Vector3 ComputeRingForward(ReadOnlySpan<BoneRingSpec> rings, int index)
    {
        Vector3 dir;
        if (index == 0) dir = rings[1].Center - rings[0].Center;
        else if (index == rings.Length - 1) dir = rings[index].Center - rings[index - 1].Center;
        else dir = rings[index + 1].Center - rings[index - 1].Center;

        return dir.LengthSquared() > 1e-8f ? dir.Normalized() : Vector3.Forward;
    }

    private static void AddQuad(
        SurfaceTool st,
        Vector3 a, Vector3 b, Vector3 c, Vector3 d,
        Color ca, Color cb, Color cc, Color cd,
        float u0, float u1, float v0, float v1)
    {
        st.SetColor(ca); st.SetUV(new Vector2(u0, v0)); st.AddVertex(a);
        st.SetColor(cb); st.SetUV(new Vector2(u1, v0)); st.AddVertex(b);
        st.SetColor(cc); st.SetUV(new Vector2(u1, v1)); st.AddVertex(c);

        st.SetColor(ca); st.SetUV(new Vector2(u0, v0)); st.AddVertex(a);
        st.SetColor(cc); st.SetUV(new Vector2(u1, v1)); st.AddVertex(c);
        st.SetColor(cd); st.SetUV(new Vector2(u0, v1)); st.AddVertex(d);
    }
}
