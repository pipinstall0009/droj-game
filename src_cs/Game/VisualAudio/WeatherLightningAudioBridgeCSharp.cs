#nullable enable
using Godot;
using System;
using System.Collections.Generic;

namespace Droj.Game.VisualAudio;

/// <summary>
/// Schedules arctic storm lightning flashes and computes realistic cold-air thunder delays
/// (324 m/s at -12C), triggering rumble callbacks on arrival.
/// </summary>
public sealed partial class WeatherLightningAudioBridgeCSharp : Node
{
    private sealed class PendingThunder
    {
        public float DelayRemaining;
        public float DistanceM;
        public float Intensity;
    }

    public const float ColdSoundSpeedMs = 324.0f;

    [Export] public NodePath FlashLightPath { get; set; } = new();

    private DirectionalLight3D? _flashLight;
    private float _flashEnergy;
    private readonly List<PendingThunder> _pending = new(8);

    public event Action<float, float>? ThunderArrived;

    public override void _Ready()
    {
        _flashLight = GetNodeOrNull<DirectionalLight3D>(FlashLightPath);
    }

    public override void _Process(double delta)
    {
        float dt = Math.Clamp((float)delta, 0.0f, 0.1f);
        if (_flashEnergy > 0.0f)
        {
            _flashEnergy = Math.Max(0.0f, _flashEnergy - dt * 11.5f);
            if (_flashLight is not null)
            {
                _flashLight.LightEnergy = _flashEnergy;
                _flashLight.Visible = _flashEnergy > 0.02f;
            }
        }

        for (int i = _pending.Count - 1; i >= 0; i--)
        {
            _pending[i].DelayRemaining -= dt;
            if (_pending[i].DelayRemaining <= 0.0f)
            {
                ThunderArrived?.Invoke(_pending[i].DistanceM, _pending[i].Intensity);
                _pending.RemoveAt(i);
            }
        }
    }

    public float TriggerLightning(float distanceM = 420.0f, float intensity = 0.9f)
    {
        float d = Math.Clamp(distanceM, 40.0f, 3200.0f);
        float power = Math.Clamp(intensity, 0.2f, 1.5f);
        _flashEnergy = 2.6f * power;
        if (_flashLight is not null)
        {
            _flashLight.LightColor = new Color(0.76f, 0.88f, 1.0f);
            _flashLight.LightEnergy = _flashEnergy;
            _flashLight.Visible = true;
        }

        float delaySec = d / ColdSoundSpeedMs;
        _pending.Add(new PendingThunder
        {
            DelayRemaining = delaySec,
            DistanceM = d,
            Intensity = power
        });
        return delaySec;
    }
}
