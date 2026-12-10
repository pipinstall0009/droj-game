#nullable enable
using Godot;
using System;
using System.Collections.Generic;

namespace Droj.Game.VisualAudio;

/// <summary>
/// Manages spatialized 3D ambient emitters (hearths, waterfalls, howling ridge vents)
/// with distance-based voice culling so distant emitters stay silent and zero-cost.
/// </summary>
public sealed partial class SpatialAmbienceEmitterCSharp : Node
{
    private sealed class EmitterEntry
    {
        public required AudioStreamPlayer3D Player { get; init; }
        public float MaxActiveDistanceM { get; init; }
        public float BaseVolumeDb { get; init; }
    }

    private readonly List<EmitterEntry> _emitters = new(32);

    public void RegisterEmitter(AudioStreamPlayer3D player, float maxDistanceM = 36.0f, float baseVolumeDb = -4.0f)
    {
        for (int i = 0; i < _emitters.Count; i++)
        {
            if (_emitters[i].Player == player) return;
        }
        player.MaxDistance = maxDistanceM;
        player.Bus = AudioServer.GetBusIndex("Ambience") >= 0 ? "Ambience" : "Master";
        _emitters.Add(new EmitterEntry
        {
            Player = player,
            MaxActiveDistanceM = Math.Max(4.0f, maxDistanceM),
            BaseVolumeDb = baseVolumeDb
        });
    }

    public int UpdateEmitters(Vector3 listenerPos, float delta)
    {
        float dt = Math.Clamp(delta, 0.0f, 0.1f);
        int activeCount = 0;

        for (int i = _emitters.Count - 1; i >= 0; i--)
        {
            EmitterEntry entry = _emitters[i];
            if (!GodotObject.IsInstanceValid(entry.Player))
            {
                _emitters.RemoveAt(i);
                continue;
            }

            float dist = listenerPos.DistanceTo(entry.Player.GlobalPosition);
            bool inRange = dist < entry.MaxActiveDistanceM;
            if (inRange)
            {
                activeCount++;
                if (!entry.Player.Playing && entry.Player.Stream is not null)
                {
                    entry.Player.Play();
                }
                float fade = 1.0f - (dist / entry.MaxActiveDistanceM);
                float targetDb = entry.BaseVolumeDb + Mathf.LinearToDb(Math.Clamp(fade, 0.01f, 1.0f));
                entry.Player.VolumeDb = Mathf.Lerp(entry.Player.VolumeDb, targetDb, Math.Clamp(dt * 5.0f, 0.0f, 1.0f));
            }
            else if (entry.Player.Playing)
            {
                entry.Player.Stop();
            }
        }

        return activeCount;
    }
}
