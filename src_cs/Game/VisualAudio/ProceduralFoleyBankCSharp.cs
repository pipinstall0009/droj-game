#nullable enable
using Godot;
using System;

namespace Droj.Game.VisualAudio;

/// <summary>
/// Real-time procedural PCM audio synthesizer backed by AudioStreamGenerator.
/// Generates snow footsteps, metallic parry clangs, Karplus-Strong bow twangs, and UI chimes
/// with pre-allocated voice pools and zero per-frame heap allocations.
/// </summary>
public sealed partial class ProceduralFoleyBankCSharp : Node
{
    public enum FoleyKind
    {
        SnowStep = 0,
        StoneStep = 1,
        ParryClang = 2,
        BladeWhoosh = 3,
        BowTwang = 4,
        UiRuneChime = 5
    }

    private struct Voice
    {
        public bool Active;
        public FoleyKind Kind;
        public float Age;
        public float Duration;
        public float Gain;
        public float Pan;
        public float FreqHz;
        public float PhaseA;
        public float PhaseB;
        public float FilterA;
        public float FilterB;
        public uint Rng;
        public int KsLen;
        public int KsIdx;
    }

    [Export] public float MixRateHz { get; set; } = 44100.0f;
    [Export] public float BufferLengthSec { get; set; } = 0.08f;
    [Export] public string TargetBusName { get; set; } = "SFX";

    private const int MaxVoices = 12;
    private const int KsBufferStride = 256;
    private readonly Voice[] _voices = new Voice[MaxVoices];
    private readonly float[] _ksLines = new float[MaxVoices * KsBufferStride];
    private readonly Vector2[] _frameScratch = new Vector2[1024];

    private AudioStreamPlayer? _player;
    private AudioStreamGeneratorPlayback? _playback;

    public override void _Ready()
    {
        var stream = new AudioStreamGenerator
        {
            MixRate = MixRateHz,
            BufferLength = BufferLengthSec
        };

        _player = new AudioStreamPlayer
        {
            Name = "ProceduralFoleyPlayer",
            Stream = stream,
            Bus = AudioServer.GetBusIndex(TargetBusName) >= 0 ? TargetBusName : "Master"
        };
        AddChild(_player);
        _player.Play();
        _playback = _player.GetStreamPlayback() as AudioStreamGeneratorPlayback;
    }

    public override void _Process(double delta)
    {
        if (_playback is null)
        {
            return;
        }
        int framesAvailable = Math.Min(_playback.GetFramesAvailable(), _frameScratch.Length);
        if (framesAvailable <= 0)
        {
            return;
        }

        FillStereoBuffer(framesAvailable);
        var slice = new Vector2[framesAvailable];
        Array.Copy(_frameScratch, slice, framesAvailable);
        _playback.PushBuffer(slice);
    }

    public void TriggerFoley(FoleyKind kind, float intensity = 0.85f, float pan = 0.0f, float pitchScale = 1.0f, uint seed = 0x1234ABCDu)
    {
        int slot = FindVoiceSlot();
        ref Voice v = ref _voices[slot];
        v = default;
        v.Active = true;
        v.Kind = kind;
        v.Gain = Math.Clamp(intensity, 0.05f, 1.4f);
        v.Pan = Math.Clamp(pan, -1.0f, 1.0f);
        v.Rng = seed == 0u ? 0xCAFEBABEu : seed;
        float pitch = Math.Clamp(pitchScale, 0.5f, 2.0f);

        switch (kind)
        {
            case FoleyKind.SnowStep:
                v.Duration = 0.24f;
                v.FreqHz = 1120.0f * pitch;
                break;
            case FoleyKind.StoneStep:
                v.Duration = 0.14f;
                v.FreqHz = 280.0f * pitch;
                break;
            case FoleyKind.ParryClang:
                v.Duration = 0.72f;
                v.FreqHz = 760.0f * pitch;
                break;
            case FoleyKind.BladeWhoosh:
                v.Duration = 0.22f;
                v.FreqHz = 540.0f * pitch;
                break;
            case FoleyKind.BowTwang:
                v.Duration = 0.55f;
                v.FreqHz = 196.0f * pitch;
                v.KsLen = Math.Clamp((int)(MixRateHz / Math.Max(80.0f, v.FreqHz)), 16, KsBufferStride - 1);
                int baseOffset = slot * KsBufferStride;
                for (int i = 0; i < v.KsLen; i++)
                {
                    _ksLines[baseOffset + i] = NextNoise(ref v.Rng) * 0.85f;
                }
                break;
            case FoleyKind.UiRuneChime:
                v.Duration = 0.45f;
                v.FreqHz = 528.0f * pitch;
                break;
        }
    }

    public int GetActiveVoiceCount()
    {
        int count = 0;
        for (int i = 0; i < MaxVoices; i++)
        {
            if (_voices[i].Active) count++;
        }
        return count;
    }

    private int FindVoiceSlot()
    {
        int oldest = 0;
        float maxAge = -1.0f;
        for (int i = 0; i < MaxVoices; i++)
        {
            if (!_voices[i].Active) return i;
            if (_voices[i].Age > maxAge)
            {
                maxAge = _voices[i].Age;
                oldest = i;
            }
        }
        return oldest;
    }

    private void FillStereoBuffer(int frameCount)
    {
        float dt = 1.0f / Math.Max(8000.0f, MixRateHz);
        for (int f = 0; f < frameCount; f++)
        {
            float mixL = 0.0f;
            float mixR = 0.0f;
            for (int i = 0; i < MaxVoices; i++)
            {
                if (!_voices[i].Active) continue;
                float mono = SampleVoice(i, ref _voices[i], dt);
                float angle = (_voices[i].Pan + 1.0f) * 0.25f * MathF.PI;
                mixL += mono * MathF.Cos(angle);
                mixR += mono * MathF.Sin(angle);
            }
            _frameScratch[f] = new Vector2(MathF.Tanh(mixL), MathF.Tanh(mixR));
        }
    }

    private float SampleVoice(int slot, ref Voice v, float dt)
    {
        if (v.Age >= v.Duration)
        {
            v.Active = false;
            return 0.0f;
        }

        float t = Math.Clamp(v.Age / Math.Max(0.001f, v.Duration), 0.0f, 1.0f);
        float s = 0.0f;

        switch (v.Kind)
        {
            case FoleyKind.SnowStep:
            {
                float env = MathF.Sin(t * MathF.PI) * MathF.Exp(-t * 3.5f);
                float noise = NextNoise(ref v.Rng);
                float f = Math.Clamp(2.0f * MathF.Sin(MathF.PI * v.FreqHz / MixRateHz), 0.02f, 0.75f);
                v.FilterA += f * (noise - v.FilterA - 0.35f * v.FilterB);
                v.FilterB += f * v.FilterA;
                s = v.FilterB * env * 0.85f;
                break;
            }
            case FoleyKind.StoneStep:
            {
                float env = MathF.Exp(-t * 14.0f);
                v.PhaseA += MathF.Tau * v.FreqHz * (1.0f - t * 0.35f) * dt;
                s = MathF.Sin(v.PhaseA) * env * 0.85f;
                break;
            }
            case FoleyKind.ParryClang:
            {
                float env1 = MathF.Exp(-t * 5.2f);
                float env2 = MathF.Exp(-t * 9.8f);
                v.PhaseA += MathF.Tau * v.FreqHz * dt;
                v.PhaseB += MathF.Tau * (v.FreqHz * 2.756f) * dt;
                float fm = MathF.Sin(v.PhaseB) * 1.6f * env2;
                s = MathF.Sin(v.PhaseA + fm) * 0.55f * env1 + MathF.Sin(v.PhaseB) * 0.25f * env2;
                break;
            }
            case FoleyKind.BladeWhoosh:
            {
                float env = MathF.Sin(t * MathF.PI);
                float sweep = v.FreqHz * (0.4f + 1.4f * MathF.Sin(t * MathF.PI));
                float f = Math.Clamp(2.0f * MathF.Sin(MathF.PI * sweep / MixRateHz), 0.02f, 0.85f);
                float noise = NextNoise(ref v.Rng);
                v.FilterA += f * (noise - v.FilterA - 0.22f * v.FilterB);
                v.FilterB += f * v.FilterA;
                s = v.FilterB * env;
                break;
            }
            case FoleyKind.BowTwang:
            {
                int baseOffset = slot * KsBufferStride;
                int nextIdx = (v.KsIdx + 1) % Math.Max(1, v.KsLen);
                float avg = 0.992f * 0.5f * (_ksLines[baseOffset + v.KsIdx] + _ksLines[baseOffset + nextIdx]);
                _ksLines[baseOffset + v.KsIdx] = avg;
                v.KsIdx = nextIdx;
                s = avg * (1.0f - t * 0.3f);
                break;
            }
            case FoleyKind.UiRuneChime:
            {
                float env = MathF.Exp(-t * 5.0f) * Math.Min(1.0f, t * 20.0f);
                v.PhaseA += MathF.Tau * v.FreqHz * dt;
                v.PhaseB += MathF.Tau * (v.FreqHz * 1.5f) * dt;
                s = (MathF.Sin(v.PhaseA) * 0.65f + MathF.Sin(v.PhaseB) * 0.35f) * env;
                break;
            }
        }

        v.Age += dt;
        return Math.Clamp(s * v.Gain, -1.0f, 1.0f);
    }

    private static float NextNoise(ref uint state)
    {
        state ^= state << 13;
        state ^= state >> 17;
        state ^= state << 5;
        return ((state & 0x00FFFFFFu) / (float)0x01000000u) * 2.0f - 1.0f;
    }
}
