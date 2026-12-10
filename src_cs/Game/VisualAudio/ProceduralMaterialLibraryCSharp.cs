#nullable enable
using Godot;
using System.Collections.Generic;

namespace Droj.Game.VisualAudio;

/// <summary>
/// Central factory and cache for Nordic PBR and ShaderMaterial presets
/// (sparkle snow, glacial refractive ice, freezing fjord water, hearth fire, and runic steel).
/// </summary>
public sealed class ProceduralMaterialLibraryCSharp
{
    public const string MatSnowSparkle = "snow_sparkle";
    public const string MatGlacialIce = "glacial_ice";
    public const string MatFjordWater = "fjord_water";
    public const string MatHearthFire = "hearth_fire";
    public const string MatRunicSteel = "runic_steel";

    private readonly Dictionary<string, Material> _cache = new();

    public Material GetOrCreateMaterial(string key)
    {
        if (_cache.TryGetValue(key, out Material? existing))
        {
            return existing;
        }

        Material created = key switch
        {
            MatSnowSparkle => BuildShaderOrFallback("res://shaders/snow_sparkle_pbr.gdshader", new Color(0.90f, 0.94f, 0.98f), 0.78f, 0.0f),
            MatGlacialIce => BuildShaderOrFallback("res://shaders/ice_refraction_caustics.gdshader", new Color(0.56f, 0.84f, 0.96f), 0.12f, 0.02f),
            MatFjordWater => BuildShaderOrFallback("res://shaders/water_fjord_ice_edge.gdshader", new Color(0.10f, 0.28f, 0.38f), 0.08f, 0.04f),
            MatHearthFire => BuildShaderOrFallback("res://shaders/campfire_volumetric_ember.gdshader", new Color(1.0f, 0.45f, 0.10f), 0.90f, 0.0f),
            MatRunicSteel => BuildShaderOrFallback("res://shaders/runic_weapon_aura.gdshader", new Color(0.45f, 0.50f, 0.56f), 0.32f, 0.88f),
            _ => BuildStandardPbr(new Color(0.65f, 0.68f, 0.72f), 0.65f, 0.0f)
        };

        _cache[key] = created;
        return created;
    }

    public void UpdateSnowFootprintTexture(Texture2D? footprintTex)
    {
        if (_cache.TryGetValue(MatSnowSparkle, out Material? mat) && mat is ShaderMaterial sm && footprintTex is not null)
        {
            sm.SetShaderParameter("footprint_map", footprintTex);
        }
    }

    public void UpdateRunicCharge(float charge01, Color runeColor)
    {
        if (_cache.TryGetValue(MatRunicSteel, out Material? mat) && mat is ShaderMaterial sm)
        {
            sm.SetShaderParameter("rune_charge", Mathf.Clamp(charge01, 0.0f, 1.0f));
            sm.SetShaderParameter("rune_color", runeColor);
        }
    }

    public void ClearCache()
    {
        _cache.Clear();
    }

    private static Material BuildShaderOrFallback(string shaderPath, Color albedo, float roughness, float metallic)
    {
        if (ResourceLoader.Exists(shaderPath))
        {
            var sh = ResourceLoader.Load<Shader>(shaderPath);
            if (sh is not null)
            {
                return new ShaderMaterial { Shader = sh };
            }
        }
        return BuildStandardPbr(albedo, roughness, metallic);
    }

    private static StandardMaterial3D BuildStandardPbr(Color albedo, float roughness, float metallic)
    {
        return new StandardMaterial3D
        {
            AlbedoColor = albedo,
            Roughness = roughness,
            Metallic = metallic
        };
    }
}
