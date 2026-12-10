#nullable enable
using Godot;
using System;

namespace Droj.Game.VisualAudio;

/// <summary>
/// Builds and modulates the Godot AudioServer bus hierarchy (Master, SFX, Ambience, Music, CavernReverb)
/// with real-time cavern reverb, blizzard low-pass occlusion, and combat ducking.
/// </summary>
public sealed partial class DynamicAudioBusDirectorCSharp : Node
{
    public const string BusMaster = "Master";
    public const string BusSfx = "SFX";
    public const string BusAmbience = "Ambience";
    public const string BusMusic = "Music";
    public const string BusCavernReverb = "CavernReverb";

    private AudioEffectReverb? _cavernReverb;
    private AudioEffectLowPassFilter? _ambienceLowPass;
    private AudioEffectCompressor? _masterLimiter;

    private float _targetIndoorBlend;
    private float _currentIndoorBlend;
    private float _targetBlizzard;
    private float _currentBlizzard;
    private float _combatDuckTimer;

    public override void _Ready()
    {
        EnsureBus(BusSfx, BusMaster);
        EnsureBus(BusAmbience, BusMaster);
        EnsureBus(BusMusic, BusMaster);
        EnsureBus(BusCavernReverb, BusMaster);

        AttachMasterEffects();
        AttachAmbienceEffects();
        AttachCavernReverbEffects();
    }

    public override void _Process(double delta)
    {
        float dt = (float)delta;
        _currentIndoorBlend = Mathf.Lerp(_currentIndoorBlend, _targetIndoorBlend, Math.Clamp(dt * 3.5f, 0.0f, 1.0f));
        _currentBlizzard = Mathf.Lerp(_currentBlizzard, _targetBlizzard, Math.Clamp(dt * 2.0f, 0.0f, 1.0f));
        _combatDuckTimer = Math.Max(0.0f, _combatDuckTimer - dt);

        if (_ambienceLowPass is not null)
        {
            float outdoorCutoff = Mathf.Lerp(18500.0f, 6200.0f, _currentBlizzard);
            float indoorCutoff = 920.0f;
            _ambienceLowPass.CutoffHz = Mathf.Lerp(outdoorCutoff, indoorCutoff, _currentIndoorBlend);
        }

        if (_cavernReverb is not null)
        {
            _cavernReverb.Wet = Mathf.Lerp(0.12f, 0.58f, _currentIndoorBlend);
            _cavernReverb.RoomSize = Mathf.Lerp(0.35f, 0.88f, _currentIndoorBlend);
        }

        int musicIdx = AudioServer.GetBusIndex(BusMusic);
        if (musicIdx >= 0)
        {
            float duckDb = _combatDuckTimer > 0.0f ? -4.5f : 0.0f;
            float currentDb = AudioServer.GetBusVolumeDb(musicIdx);
            AudioServer.SetBusVolumeDb(musicIdx, Mathf.Lerp(currentDb, duckDb, Math.Clamp(dt * 6.0f, 0.0f, 1.0f)));
        }
    }

    public void SetAcousticEnvironment(float indoorBlend, float blizzardIntensity)
    {
        _targetIndoorBlend = Math.Clamp(indoorBlend, 0.0f, 1.0f);
        _targetBlizzard = Math.Clamp(blizzardIntensity, 0.0f, 1.0f);
    }

    public void TriggerCombatDuck(float durationSec = 0.65f)
    {
        _combatDuckTimer = Math.Max(_combatDuckTimer, Math.Clamp(durationSec, 0.1f, 3.0f));
    }

    public static void SetBusLinearVolume(string busName, float linear01)
    {
        int idx = AudioServer.GetBusIndex(busName);
        if (idx < 0) return;
        float clamped = Math.Clamp(linear01, 0.0001f, 1.5f);
        AudioServer.SetBusVolumeDb(idx, Mathf.LinearToDb(clamped));
    }

    private static void EnsureBus(string busName, string sendTo)
    {
        int idx = AudioServer.GetBusIndex(busName);
        if (idx < 0)
        {
            AudioServer.AddBus();
            idx = AudioServer.BusCount - 1;
            AudioServer.SetBusName(idx, busName);
        }
        AudioServer.SetBusSend(idx, sendTo);
    }

    private void AttachMasterEffects()
    {
        int idx = AudioServer.GetBusIndex(BusMaster);
        if (idx < 0) return;
        if (AudioServer.GetBusEffectCount(idx) == 0)
        {
            _masterLimiter = new AudioEffectCompressor
            {
                Threshold = -3.0f,
                Ratio = 8.0f,
                AttackUs = 120.0f,
                ReleaseMs = 120.0f
            };
            AudioServer.AddBusEffect(idx, _masterLimiter);
        }
    }

    private void AttachAmbienceEffects()
    {
        int idx = AudioServer.GetBusIndex(BusAmbience);
        if (idx < 0) return;
        if (AudioServer.GetBusEffectCount(idx) == 0)
        {
            _ambienceLowPass = new AudioEffectLowPassFilter
            {
                CutoffHz = 16000.0f,
                Resonance = 0.65f
            };
            AudioServer.AddBusEffect(idx, _ambienceLowPass);
        }
    }

    private void AttachCavernReverbEffects()
    {
        int idx = AudioServer.GetBusIndex(BusCavernReverb);
        if (idx < 0) return;
        if (AudioServer.GetBusEffectCount(idx) == 0)
        {
            _cavernReverb = new AudioEffectReverb
            {
                RoomSize = 0.72f,
                Damping = 0.42f,
                Spread = 0.85f,
                Wet = 0.25f,
                Dry = 0.85f
            };
            AudioServer.AddBusEffect(idx, _cavernReverb);
        }
    }
}
