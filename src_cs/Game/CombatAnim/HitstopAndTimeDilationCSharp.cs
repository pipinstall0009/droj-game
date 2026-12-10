#nullable enable
using Godot;
using System;

namespace Droj.Game.CombatAnim;

/// <summary>
/// Asymmetric Hitstop / Hitlag controller: freezes animation speed on impact
/// and applies brief parry time-dilation ramp for tactile combat weight.
/// </summary>
public sealed partial class HitstopAndTimeDilationCSharp : Node
{
    private float _hitstopRemaining;
    private float _slowMoRemaining;
    private float _slowMoScale = 1.0f;

    public bool IsInHitstop => _hitstopRemaining > 0.0f;

    public void TriggerHitstop(float durationSec, float timeScale = 0.04f)
    {
        _hitstopRemaining = Math.Max(_hitstopRemaining, Math.Clamp(durationSec, 0.02f, 0.25f));
        Engine.TimeScale = Math.Clamp(timeScale, 0.01f, 0.25f);
    }

    public void TriggerParrySlowMo(float durationSec = 0.22f, float timeScale = 0.35f)
    {
        _slowMoRemaining = Math.Max(_slowMoRemaining, Math.Clamp(durationSec, 0.05f, 0.6f));
        _slowMoScale = Math.Clamp(timeScale, 0.15f, 0.85f);
    }

    public override void _Process(double delta)
    {
        float unscaledDt = (float)(delta / Math.Max(0.01, Engine.TimeScale));
        if (_hitstopRemaining > 0.0f)
        {
            _hitstopRemaining = Math.Max(0.0f, _hitstopRemaining - unscaledDt);
            if (_hitstopRemaining == 0.0f)
            {
                Engine.TimeScale = _slowMoRemaining > 0.0f ? _slowMoScale : 1.0f;
            }
            return;
        }

        if (_slowMoRemaining > 0.0f)
        {
            _slowMoRemaining = Math.Max(0.0f, _slowMoRemaining - unscaledDt);
            Engine.TimeScale = _slowMoRemaining > 0.0f ? _slowMoScale : 1.0f;
        }
    }
}
