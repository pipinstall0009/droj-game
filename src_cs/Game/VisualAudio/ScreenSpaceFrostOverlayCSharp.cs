#nullable enable
using Godot;
using System;

namespace Droj.Game.VisualAudio;

/// <summary>
/// Full-screen CanvasLayer controller for frost_hit_postprocess.gdshader,
/// driving hypothermia border crystals, damage chromatic aberration, and parry shockwave pulses.
/// </summary>
public sealed partial class ScreenSpaceFrostOverlayCSharp : CanvasLayer
{
    [Export] public string FrostShaderPath { get; set; } = "res://shaders/frost_hit_postprocess.gdshader";

    private ColorRect? _rect;
    private ShaderMaterial? _material;
    private float _frostLevel;
    private float _hitFlash;
    private float _parryPulse;

    public override void _Ready()
    {
        Layer = 40;
        _rect = new ColorRect
        {
            Name = "FrostPostProcessRect",
            MouseFilter = Control.MouseFilterEnum.Ignore
        };
        _rect.SetAnchorsPreset(Control.LayoutPreset.FullRect);

        if (ResourceLoader.Exists(FrostShaderPath))
        {
            var sh = ResourceLoader.Load<Shader>(FrostShaderPath);
            if (sh is not null)
            {
                _material = new ShaderMaterial { Shader = sh };
                _rect.Material = _material;
            }
        }

        AddChild(_rect);
        SyncUniforms();
    }

    public override void _Process(double delta)
    {
        float dt = Math.Clamp((float)delta, 0.0f, 0.1f);
        if (_hitFlash > 0.0f) _hitFlash = Math.Max(0.0f, _hitFlash - dt * 3.2f);
        if (_parryPulse > 0.0f) _parryPulse = Math.Max(0.0f, _parryPulse - dt * 2.6f);
        SyncUniforms();
    }

    public void SetHypothermiaRatio(float ratio01)
    {
        _frostLevel = Math.Clamp(ratio01, 0.0f, 1.0f);
    }

    public void TriggerHitFlash(float intensity = 0.85f)
    {
        _hitFlash = Math.Clamp(Math.Max(_hitFlash, intensity), 0.0f, 1.0f);
    }

    public void TriggerParryPulse(float intensity = 1.0f)
    {
        _parryPulse = Math.Clamp(Math.Max(_parryPulse, intensity), 0.0f, 1.0f);
    }

    private void SyncUniforms()
    {
        if (_material is null) return;
        _material.SetShaderParameter("frost_intensity", _frostLevel);
        _material.SetShaderParameter("hit_flash", _hitFlash);
        _material.SetShaderParameter("parry_pulse", _parryPulse);
    }
}
