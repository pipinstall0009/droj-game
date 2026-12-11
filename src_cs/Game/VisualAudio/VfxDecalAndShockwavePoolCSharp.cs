#nullable enable
using Godot;
using System;

namespace Droj.Game.VisualAudio;

/// <summary>
/// Pre-allocated object pool for 3D shockwave rings and frostburst impact crystals.
/// Uses custom procedural ArrayMesh geometry (zero primitive meshes).
/// </summary>
public sealed partial class VfxDecalAndShockwavePoolCSharp : Node3D
{
    private sealed class ShockwaveSlot
    {
        public required MeshInstance3D Mesh { get; init; }
        public required StandardMaterial3D Material { get; init; }
        public bool Active { get; set; }
        public float Age { get; set; }
        public float Duration { get; set; }
        public float MaxScale { get; set; }
    }

    [Export] public int PoolCapacity { get; set; } = 16;

    private ShockwaveSlot[] _slots = Array.Empty<ShockwaveSlot>();
    private int _cursor;
    private ArrayMesh? _ringMesh;

    public override void _Ready()
    {
        _ringMesh = BuildProceduralRingMesh(24, 0.72f, 1.0f);
        int cap = Math.Clamp(PoolCapacity, 4, 64);
        _slots = new ShockwaveSlot[cap];

        for (int i = 0; i < cap; i++)
        {
            var mat = new StandardMaterial3D
            {
                ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
                Transparency = BaseMaterial3D.TransparencyEnum.Alpha,
                CullMode = BaseMaterial3D.CullModeEnum.Disabled,
                AlbedoColor = new Color(0.55f, 0.85f, 1.0f, 0.0f),
                EmissionEnabled = true,
                Emission = new Color(0.55f, 0.85f, 1.0f),
                EmissionEnergyMultiplier = 2.4f
            };
            var mi = new MeshInstance3D
            {
                Name = $"ShockwaveRing_{i}",
                Mesh = _ringMesh,
                MaterialOverride = mat,
                Visible = false,
                CastShadow = GeometryInstance3D.ShadowCastingSetting.Off
            };
            AddChild(mi);
            _slots[i] = new ShockwaveSlot { Mesh = mi, Material = mat };
        }
    }

    public override void _Process(double delta)
    {
        float dt = (float)delta;
        for (int i = 0; i < _slots.Length; i++)
        {
            ShockwaveSlot s = _slots[i];
            if (!s.Active) continue;

            s.Age += dt;
            if (s.Age >= s.Duration)
            {
                s.Active = false;
                s.Mesh.Visible = false;
                continue;
            }

            float t = s.Age / Math.Max(0.01f, s.Duration);
            float easeOut = 1.0f - MathF.Pow(1.0f - t, 3.0f);
            float scale = 0.25f + (s.MaxScale - 0.25f) * easeOut;
            s.Mesh.Scale = new Vector3(scale, 1.0f, scale);

            Color c = s.Material.AlbedoColor;
            c.A = (1.0f - t) * 0.85f;
            s.Material.AlbedoColor = c;
        }
    }

    public void SpawnShockwave(Vector3 worldPos, Color tint, float maxScale = 3.2f, float durationSec = 0.42f)
    {
        if (_slots.Length == 0) return;

        ShockwaveSlot s = _slots[_cursor];
        _cursor = (_cursor + 1) % _slots.Length;

        s.Active = true;
        s.Age = 0.0f;
        s.Duration = Math.Clamp(durationSec, 0.1f, 2.0f);
        s.MaxScale = Math.Clamp(maxScale, 0.5f, 12.0f);
        s.Mesh.GlobalPosition = worldPos + new Vector3(0.0f, 0.08f, 0.0f);
        s.Mesh.Scale = new Vector3(0.25f, 1.0f, 0.25f);
        s.Mesh.Visible = true;
        s.Material.AlbedoColor = new Color(tint.R, tint.G, tint.B, 0.85f);
        s.Material.Emission = tint;
    }

    private static ArrayMesh BuildProceduralRingMesh(int segments, float innerRadius, float outerRadius)
    {
        var st = new SurfaceTool();
        st.Begin(Mesh.PrimitiveType.Triangles);

        for (int i = 0; i < segments; i++)
        {
            float a0 = (i / (float)segments) * MathF.Tau;
            float a1 = ((i + 1) / (float)segments) * MathF.Tau;

            Vector3 i0 = new(MathF.Cos(a0) * innerRadius, 0.0f, MathF.Sin(a0) * innerRadius);
            Vector3 o0 = new(MathF.Cos(a0) * outerRadius, 0.0f, MathF.Sin(a0) * outerRadius);
            Vector3 i1 = new(MathF.Cos(a1) * innerRadius, 0.0f, MathF.Sin(a1) * innerRadius);
            Vector3 o1 = new(MathF.Cos(a1) * outerRadius, 0.0f, MathF.Sin(a1) * outerRadius);

            st.SetNormal(Vector3.Up);
            st.SetUV(new Vector2(0.0f, 0.0f));
            st.AddVertex(i0);
            st.SetUV(new Vector2(1.0f, 0.0f));
            st.AddVertex(o0);
            st.SetUV(new Vector2(1.0f, 1.0f));
            st.AddVertex(o1);

            st.SetUV(new Vector2(0.0f, 0.0f));
            st.AddVertex(i0);
            st.SetUV(new Vector2(1.0f, 1.0f));
            st.AddVertex(o1);
            st.SetUV(new Vector2(0.0f, 1.0f));
            st.AddVertex(i1);
        }

        return st.Commit();
    }
}
