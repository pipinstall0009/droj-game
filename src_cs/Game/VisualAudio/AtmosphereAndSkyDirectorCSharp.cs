#nullable enable
using Godot;
using System;

namespace Droj.Game.VisualAudio;

/// <summary>
/// Drives WorldEnvironment, DirectionalLight3D, Aurora Sky Shader, and FogVolume density
/// from physical Nordic time-of-day, blizzard intensity, and ambient temperature.
/// </summary>
public sealed partial class AtmosphereAndSkyDirectorCSharp : Node
{
    [Export] public NodePath WorldEnvironmentPath { get; set; } = new();
    [Export] public NodePath SunLightPath { get; set; } = new();
    [Export] public NodePath MoonLightPath { get; set; } = new();
    [Export] public NodePath BlizzardFogVolumePath { get; set; } = new();

    private WorldEnvironment? _worldEnv;
    private DirectionalLight3D? _sunLight;
    private DirectionalLight3D? _moonLight;
    private FogVolume? _fogVolume;
    private ShaderMaterial? _skyMaterial;
    private ShaderMaterial? _fogVolumeMaterial;

    public override void _Ready()
    {
        _worldEnv = GetNodeOrNull<WorldEnvironment>(WorldEnvironmentPath);
        _sunLight = GetNodeOrNull<DirectionalLight3D>(SunLightPath);
        _moonLight = GetNodeOrNull<DirectionalLight3D>(MoonLightPath);
        _fogVolume = GetNodeOrNull<FogVolume>(BlizzardFogVolumePath);

        if (_worldEnv?.Environment?.Sky?.SkyMaterial is ShaderMaterial sm)
        {
            _skyMaterial = sm;
        }
        if (_fogVolume?.Material is ShaderMaterial fm)
        {
            _fogVolumeMaterial = fm;
        }
    }

    public void ApplyAtmosphere(float timeOfDayHours, float blizzardIntensity, float ambientTempC, float windSpeed)
    {
        float blizzard = Math.Clamp(blizzardIntensity, 0.0f, 1.0f);
        float hourAngle = (timeOfDayHours - 12.0f) * 15.0f * (MathF.PI / 180.0f);
        float latRad = 66.5f * (MathF.PI / 180.0f);
        float declRad = -20.5f * (MathF.PI / 180.0f);

        float sinElev = MathF.Sin(latRad) * MathF.Sin(declRad) +
                        MathF.Cos(latRad) * MathF.Cos(declRad) * MathF.Cos(hourAngle);
        float elevRad = MathF.Asin(Math.Clamp(sinElev, -1.0f, 1.0f));
        float elevDeg = elevRad * (180.0f / MathF.PI);

        float dayBlend = SmoothStep(-4.0f, 10.0f, elevDeg);
        float auroraVis = (1.0f - SmoothStep(-10.0f, -2.0f, elevDeg)) * (1.0f - SmoothStep(0.35f, 0.90f, blizzard));

        float kelvin = 2400.0f + dayBlend * 3600.0f;
        Color sunColor = KelvinToColor(kelvin);

        if (_sunLight is not null)
        {
            _sunLight.LightColor = sunColor;
            _sunLight.LightEnergy = dayBlend * (1.35f - blizzard * 0.85f);
            _sunLight.Rotation = new Vector3(-Math.Max(0.08f, elevRad), hourAngle, 0.0f);
        }

        if (_moonLight is not null)
        {
            _moonLight.LightColor = new Color(0.58f, 0.72f, 0.96f);
            _moonLight.LightEnergy = (1.0f - dayBlend) * (0.28f - blizzard * 0.14f);
        }

        if (_worldEnv?.Environment is not null)
        {
            Godot.Environment env = _worldEnv.Environment;
            env.FogEnabled = true;
            env.FogDensity = 0.006f + blizzard * 0.048f;
            env.VolumetricFogEnabled = true;
            env.VolumetricFogDensity = 0.014f + blizzard * 0.072f;
            float cold = SmoothStep(-10.0f, -35.0f, ambientTempC);
            env.FogLightColor = new Color(0.58f, 0.68f, 0.80f).Lerp(new Color(0.62f, 0.78f, 0.94f), cold * 0.4f);
        }

        if (_skyMaterial is not null)
        {
            _skyMaterial.SetShaderParameter("aurora_intensity", auroraVis);
            _skyMaterial.SetShaderParameter("blizzard_overcast", blizzard);
            _skyMaterial.SetShaderParameter("star_visibility", (1.0f - dayBlend) * (1.0f - blizzard * 0.9f));
        }

        if (_fogVolumeMaterial is not null)
        {
            _fogVolumeMaterial.SetShaderParameter("base_density", 0.02f + blizzard * 0.14f);
            _fogVolumeMaterial.SetShaderParameter("wind_velocity", new Vector3(windSpeed, -0.35f, windSpeed * 0.4f));
        }
    }

    public static Color KelvinToColor(float kelvin)
    {
        float k = Math.Clamp(kelvin, 1000.0f, 15000.0f) / 100.0f;
        float r, g, b;
        if (k <= 66.0f)
        {
            r = 255.0f;
            g = 99.4708025861f * MathF.Log(k) - 161.1195681661f;
            b = k <= 19.0f ? 0.0f : 138.5177312231f * MathF.Log(k - 10.0f) - 305.0447927307f;
        }
        else
        {
            r = 329.698727446f * MathF.Pow(k - 60.0f, -0.1332047592f);
            g = 288.1221695283f * MathF.Pow(k - 60.0f, -0.0755148492f);
            b = 255.0f;
        }
        return new Color(
            Math.Clamp(r / 255.0f, 0.0f, 1.0f),
            Math.Clamp(g / 255.0f, 0.0f, 1.0f),
            Math.Clamp(b / 255.0f, 0.0f, 1.0f));
    }

    private static float SmoothStep(float e0, float e1, float x)
    {
        float t = Math.Clamp((x - e0) / Math.Max(0.0001f, e1 - e0), 0.0f, 1.0f);
        return t * t * (3.0f - 2.0f * t);
    }
}
