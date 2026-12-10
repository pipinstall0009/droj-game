#nullable enable
using Godot;
using System;

namespace Droj.Game.VisualAudio;

/// <summary>
/// Real-time procedural Nordic modal music synthesizer backed by AudioStreamGenerator.
/// Generates a D-Dorian / A-Aeolian drone, bowed tagelharpa motif, war drums, and ice chimes.
/// </summary>
public sealed partial class AdaptiveMusicSynthCSharp : Node
{
    public enum ScaleMode
    {
        DDorian = 0,
        AAeolian = 1
    }

    [Export] public float MixRateHz { get; set; } = 44100.0f;
    [Export] public float Bpm { get; set; } = 78.0f;
    [Export] public float CombatTension { get; set; }
    [Export] public float BlizzardIntensity { get; set; } = 0.25f;
    [Export] public ScaleMode ActiveScale { get; set; } = ScaleMode.DDorian;

    private static readonly int[] DorianIntervals = { 0, 2, 3, 5, 7, 9, 10 };
    private static readonly int[] AeolianIntervals = { 0, 2, 3, 5, 7, 8, 10 };
    private static readonly int[] MelodyPattern = { 0, 2, 4, 3, 0, 5, 4, 2, 1, 3, 4, 6, 4, 2, 1, 0 };

    private AudioStreamPlayer? _player;
    private AudioStreamGeneratorPlayback? _playback;
    private readonly Vector2[] _scratch = new Vector2[512];

    private double _stepTimer;
    private int _stepIdx;
    private float _dronePhase;
    private float _droneFifthPhase;
    private float _tagelPhase;
    private float _tagelEnv;
    private float _tagelHz = 146.83f;
    private float _drumPhase;
    private float _drumEnv;
    private float _chimePhase;
    private float _chimeEnv;
    private float _chimeHz = 587.33f;

    public override void _Ready()
    {
        var gen = new AudioStreamGenerator
        {
            MixRate = MixRateHz,
            BufferLength = 0.10f
        };
        _player = new AudioStreamPlayer
        {
            Name = "AdaptiveMusicSynthPlayer",
            Stream = gen,
            Bus = AudioServer.GetBusIndex("Music") >= 0 ? "Music" : "Master"
        };
        AddChild(_player);
        _player.Play();
        _playback = _player.GetStreamPlayback() as AudioStreamGeneratorPlayback;
    }

    public override void _Process(double delta)
    {
        if (_playback is null) return;
        int avail = Math.Min(_playback.GetFramesAvailable(), _scratch.Length);
        if (avail <= 0) return;

        RenderBlock(avail);
        var buf = new Vector2[avail];
        Array.Copy(_scratch, buf, avail);
        _playback.PushBuffer(buf);
    }

    public void SetMusicContext(float bpm, float combatTension, float blizzardIntensity, ScaleMode scale)
    {
        Bpm = Math.Clamp(bpm, 48.0f, 175.0f);
        CombatTension = Math.Clamp(combatTension, 0.0f, 1.0f);
        BlizzardIntensity = Math.Clamp(blizzardIntensity, 0.0f, 1.0f);
        ActiveScale = scale;
    }

    private void RenderBlock(int count)
    {
        double dt = 1.0 / Math.Max(8000.0f, MixRateHz);
        double stepDur = 60.0 / Math.Max(45.0f, Bpm) / 2.0;
        float fdt = (float)dt;
        float rootHz = MidiToHz(DegreeToMidi(0, -1));

        for (int i = 0; i < count; i++)
        {
            _stepTimer += dt;
            if (_stepTimer >= stepDur)
            {
                _stepTimer -= stepDur;
                AdvanceStep();
            }

            _dronePhase = WrapPhase(_dronePhase + MathF.Tau * rootHz * fdt);
            _droneFifthPhase = WrapPhase(_droneFifthPhase + MathF.Tau * (rootHz * 1.498f) * fdt);
            float drone = (MathF.Sin(_dronePhase) * 0.6f + MathF.Sin(_droneFifthPhase) * 0.3f) * 0.22f;

            _tagelPhase = WrapPhase(_tagelPhase + MathF.Tau * _tagelHz * fdt);
            float tagelWave = MathF.Sin(_tagelPhase) * 0.65f + MathF.Sin(_tagelPhase * 2.0f) * 0.25f;
            float tagel = tagelWave * _tagelEnv * 0.20f;
            _tagelEnv *= MathF.Exp(-2.8f * fdt);

            float drumHz = 52.0f + _drumEnv * 45.0f;
            _drumPhase = WrapPhase(_drumPhase + MathF.Tau * drumHz * fdt);
            float drum = MathF.Sin(_drumPhase) * _drumEnv * 0.42f;
            _drumEnv *= MathF.Exp(-7.5f * fdt);

            _chimePhase = WrapPhase(_chimePhase + MathF.Tau * _chimeHz * fdt);
            float chime = MathF.Sin(_chimePhase) * _chimeEnv * 0.14f;
            _chimeEnv *= MathF.Exp(-4.2f * fdt);

            float l = MathF.Tanh(drone + drum + tagel * 0.85f + chime * 0.45f);
            float r = MathF.Tanh(drone + drum + tagel * 0.55f + chime * 0.85f);
            _scratch[i] = new Vector2(l, r);
        }
    }

    private void AdvanceStep()
    {
        int s = _stepIdx % 16;
        if ((s % 2) == 0)
        {
            _tagelHz = MidiToHz(DegreeToMidi(MelodyPattern[s], 0));
            _tagelEnv = 1.0f;
        }
        if (CombatTension > 0.15f && (s == 0 || s == 4 || s == 6 || s == 10 || s == 12))
        {
            _drumEnv = 0.35f + CombatTension * 0.65f;
            _drumPhase = 0.0f;
        }
        if (BlizzardIntensity > 0.2f && (s == 3 || s == 11))
        {
            _chimeHz = MidiToHz(DegreeToMidi(MelodyPattern[s], 2));
            _chimeEnv = 0.5f + BlizzardIntensity * 0.45f;
        }
        _stepIdx++;
    }

    private int DegreeToMidi(int degree, int octaveOffset)
    {
        int[] intervals = ActiveScale == ScaleMode.DDorian ? DorianIntervals : AeolianIntervals;
        int root = ActiveScale == ScaleMode.DDorian ? 50 : 45;
        int deg = ((degree % 7) + 7) % 7;
        return root + intervals[deg] + octaveOffset * 12;
    }

    private static float MidiToHz(int midi) => 440.0f * MathF.Pow(2.0f, (midi - 69) / 12.0f);
    private static float WrapPhase(float p) => p > MathF.Tau ? p - MathF.Tau : p;
}
