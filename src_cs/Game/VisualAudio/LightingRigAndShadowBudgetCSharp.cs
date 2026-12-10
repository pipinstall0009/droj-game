#nullable enable
using Godot;
using System;
using System.Collections.Generic;

namespace Droj.Game.VisualAudio;

/// <summary>
/// Enforces a strict GPU light & shadow budget (<= 12 active OmniLight3D, <= 4 shadow-casting)
/// with smooth distance fade and zero per-frame allocations.
/// </summary>
public sealed partial class LightingRigAndShadowBudgetCSharp : Node
{
    public sealed class TrackedLight
    {
        public required OmniLight3D Light { get; init; }
        public float BaseEnergy { get; set; }
        public float Priority { get; set; } = 1.0f;
        public bool WantsShadow { get; set; }
        public float LastScore { get; set; }
    }

    [Export] public int MaxActiveLights { get; set; } = 12;
    [Export] public int MaxShadowLights { get; set; } = 4;
    [Export] public float MaxLightDistanceM { get; set; } = 48.0f;

    private readonly List<TrackedLight> _registered = new(64);

    public void RegisterLight(OmniLight3D light, float baseEnergy, float priority = 1.0f, bool wantsShadow = false)
    {
        for (int i = 0; i < _registered.Count; i++)
        {
            if (_registered[i].Light == light)
            {
                _registered[i].BaseEnergy = baseEnergy;
                _registered[i].Priority = priority;
                _registered[i].WantsShadow = wantsShadow;
                return;
            }
        }
        _registered.Add(new TrackedLight
        {
            Light = light,
            BaseEnergy = baseEnergy,
            Priority = priority,
            WantsShadow = wantsShadow
        });
    }

    public void UnregisterLight(OmniLight3D light)
    {
        for (int i = _registered.Count - 1; i >= 0; i--)
        {
            if (_registered[i].Light == light)
            {
                _registered.RemoveAt(i);
            }
        }
    }

    public void UpdateBudget(Vector3 cameraPosition, float delta)
    {
        float dt = Math.Clamp(delta, 0.0f, 0.1f);
        for (int i = _registered.Count - 1; i >= 0; i--)
        {
            TrackedLight item = _registered[i];
            if (!GodotObject.IsInstanceValid(item.Light))
            {
                _registered.RemoveAt(i);
                continue;
            }
            float dist = cameraPosition.DistanceTo(item.Light.GlobalPosition);
            if (dist >= MaxLightDistanceM)
            {
                item.LastScore = -1.0f;
            }
            else
            {
                float fade = 1.0f - (dist / MaxLightDistanceM);
                item.LastScore = (item.BaseEnergy * item.Priority * fade) / (1.0f + dist * 0.1f);
            }
        }

        _registered.Sort(static (a, b) => b.LastScore.CompareTo(a.LastScore));

        int activeUsed = 0;
        int shadowUsed = 0;
        for (int i = 0; i < _registered.Count; i++)
        {
            TrackedLight item = _registered[i];
            bool enable = item.LastScore > 0.0f && activeUsed < MaxActiveLights;
            float targetEnergy = 0.0f;
            bool enableShadow = false;

            if (enable)
            {
                activeUsed++;
                float dist = cameraPosition.DistanceTo(item.Light.GlobalPosition);
                float fade = Math.Clamp(1.0f - (dist / MaxLightDistanceM), 0.0f, 1.0f);
                targetEnergy = item.BaseEnergy * fade;
                if (item.WantsShadow && shadowUsed < MaxShadowLights)
                {
                    enableShadow = true;
                    shadowUsed++;
                }
            }

            item.Light.LightEnergy = Mathf.Lerp(item.Light.LightEnergy, targetEnergy, Math.Clamp(dt * 8.0f, 0.0f, 1.0f));
            item.Light.Visible = item.Light.LightEnergy > 0.01f;
            item.Light.ShadowEnabled = enableShadow;
        }
    }
}
