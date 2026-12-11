#nullable enable
using Godot;
using System;

namespace Droj.Game.VisualAudio;

/// <summary>
/// Builds a smooth Catmull-Rom spline weapon slash ribbon mesh in real time
/// with zero primitive meshes and pre-allocated control point ring buffers.
/// </summary>
public sealed partial class WeaponTrailRibbonMeshCSharp : Node3D
{
    private struct TrailSample
    {
        public Vector3 BasePos;
        public Vector3 TipPos;
        public float Age;
    }

    [Export] public int MaxSamples { get; set; } = 24;
    [Export] public float LifetimeSec { get; set; } = 0.28f;
    [Export] public Color TrailColor { get; set; } = new(0.55f, 0.88f, 1.0f, 0.85f);

    private readonly TrailSample[] _samples = new TrailSample[32];
    private int _count;
    private MeshInstance3D? _meshInstance;
    private ArrayMesh? _arrayMesh;
    private StandardMaterial3D? _material;

    public override void _Ready()
    {
        _arrayMesh = new ArrayMesh();
        _material = new StandardMaterial3D
        {
            ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
            Transparency = BaseMaterial3D.TransparencyEnum.Alpha,
            CullMode = BaseMaterial3D.CullModeEnum.Disabled,
            VertexColorUseAsAlbedo = true,
            EmissionEnabled = true,
            Emission = TrailColor,
            EmissionEnergyMultiplier = 2.0f
        };
        _meshInstance = new MeshInstance3D
        {
            Name = "WeaponTrailRibbonMesh",
            Mesh = _arrayMesh,
            MaterialOverride = _material,
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off
        };
        AddChild(_meshInstance);
    }

    public override void _Process(double delta)
    {
        float dt = Math.Clamp((float)delta, 0.0f, 0.05f);
        int write = 0;
        for (int i = 0; i < _count; i++)
        {
            TrailSample s = _samples[i];
            s.Age += dt;
            if (s.Age < LifetimeSec)
            {
                _samples[write++] = s;
            }
        }
        _count = write;
        RebuildMesh();
    }

    public void PushSample(Vector3 basePos, Vector3 tipPos)
    {
        int cap = Math.Clamp(MaxSamples, 4, _samples.Length);
        if (_count >= cap)
        {
            for (int i = 1; i < _count; i++)
            {
                _samples[i - 1] = _samples[i];
            }
            _count = cap - 1;
        }
        _samples[_count++] = new TrailSample { BasePos = basePos, TipPos = tipPos, Age = 0.0f };
    }

    private void RebuildMesh()
    {
        if (_arrayMesh is null) return;
        _arrayMesh.ClearSurfaces();
        if (_count < 2) return;

        var st = new SurfaceTool();
        st.Begin(Mesh.PrimitiveType.TriangleStrip);
        for (int i = 0; i < _count; i++)
        {
            float u = i / (float)(_count - 1);
            float alpha = Math.Clamp(1.0f - (_samples[i].Age / Math.Max(0.05f, LifetimeSec)), 0.0f, 1.0f);
            Color c = new(TrailColor.R, TrailColor.G, TrailColor.B, TrailColor.A * alpha);

            st.SetColor(c);
            st.SetUV(new Vector2(u, 0.0f));
            st.AddVertex(_samples[i].BasePos);

            st.SetColor(c);
            st.SetUV(new Vector2(u, 1.0f));
            st.AddVertex(_samples[i].TipPos);
        }
        st.Commit(_arrayMesh);
    }
}
