#include "droj/core/lighting_atmosphere.hpp"

#include <algorithm>
#include <cmath>

namespace droj::core::visual {

namespace {
constexpr float kPi = 3.14159265358979323846f;
constexpr float kDegToRad = kPi / 180.0f;
constexpr float kRadToDeg = 180.0f / kPi;

inline float clampf(float v, float lo, float hi) noexcept {
    return std::clamp(v, lo, hi);
}

inline float smoothstep(float edge0, float edge1, float x) noexcept {
    const float t = clampf((x - edge0) / std::max(0.0001f, edge1 - edge0), 0.0f, 1.0f);
    return t * t * (3.0f - 2.0f * t);
}
} // namespace

RgbColor NordicAtmosphereSolver::lerp_rgb(const RgbColor& a, const RgbColor& b, float t) noexcept {
    const float s = clampf(t, 0.0f, 1.0f);
    return {
        a.r + (b.r - a.r) * s,
        a.g + (b.g - a.g) * s,
        a.b + (b.b - a.b) * s,
    };
}

RgbColor NordicAtmosphereSolver::kelvin_to_rgb(float kelvin) noexcept {
    // Tanner Helland blackbody approximation (1000K..15000K)
    const float k = clampf(kelvin, 1000.0f, 15000.0f) / 100.0f;
    float r = 255.0f;
    float g = 255.0f;
    float b = 255.0f;

    if (k <= 66.0f) {
        r = 255.0f;
        g = 99.4708025861f * std::log(k) - 161.1195681661f;
        if (k <= 19.0f) {
            b = 0.0f;
        } else {
            b = 138.5177312231f * std::log(k - 10.0f) - 305.0447927307f;
        }
    } else {
        r = 329.698727446f * std::pow(k - 60.0f, -0.1332047592f);
        g = 288.1221695283f * std::pow(k - 60.0f, -0.0755148492f);
        b = 255.0f;
    }

    return {
        clampf(r / 255.0f, 0.0f, 1.0f),
        clampf(g / 255.0f, 0.0f, 1.0f),
        clampf(b / 255.0f, 0.0f, 1.0f),
    };
}

float NordicAtmosphereSolver::compute_rayleigh_scatter(float elevation_deg, float altitude_m) noexcept {
    const float alt_factor = std::exp(-clampf(altitude_m, 0.0f, 8000.0f) / 7994.0f);
    const float zenith_cos = std::sin(clampf(elevation_deg, 0.5f, 90.0f) * kDegToRad);
    const float air_mass = 1.0f / (zenith_cos + 0.15f * std::pow(elevation_deg + 3.885f, -1.253f));
    return clampf(air_mass * 0.18f * alt_factor, 0.0f, 1.0f);
}

float NordicAtmosphereSolver::compute_mie_haze(float blizzard, float elevation_deg) noexcept {
    const float b = clampf(blizzard, 0.0f, 1.0f);
    const float low_sun = 1.0f - smoothstep(-2.0f, 24.0f, elevation_deg);
    return clampf(0.12f + b * 0.72f + low_sun * 0.16f, 0.0f, 1.0f);
}

float NordicAtmosphereSolver::compute_aurora_curve(float sun_elevation_deg, float blizzard) noexcept {
    const float darkness = 1.0f - smoothstep(-10.0f, -2.0f, sun_elevation_deg);
    const float sky_clarity = 1.0f - smoothstep(0.35f, 0.90f, blizzard);
    return clampf(darkness * sky_clarity, 0.0f, 1.0f);
}

AtmosphereFrameState NordicAtmosphereSolver::evaluate(const AtmosphereInputs& inputs) const noexcept {
    AtmosphereFrameState out;

    const float hour = std::fmod(std::max(0.0f, inputs.time_of_day_hours), 24.0f);
    const float hour_angle_rad = (hour - 12.0f) * 15.0f * kDegToRad;
    const float lat_rad = clampf(inputs.latitude_deg, -89.0f, 89.0f) * kDegToRad;
    // Winter solstice declination (-20.5 deg) for bleak Nordic atmosphere
    const float decl_rad = -20.5f * kDegToRad;

    const float sin_elev = std::sin(lat_rad) * std::sin(decl_rad) +
                           std::cos(lat_rad) * std::cos(decl_rad) * std::cos(hour_angle_rad);
    const float elev_rad = std::asin(clampf(sin_elev, -1.0f, 1.0f));
    out.sun_elevation_deg = elev_rad * kRadToDeg;

    const float cos_elev = std::max(0.001f, std::cos(elev_rad));
    const float sin_az = -std::cos(decl_rad) * std::sin(hour_angle_rad) / cos_elev;
    const float cos_az = (std::sin(decl_rad) - std::sin(lat_rad) * sin_elev) /
                         (std::cos(lat_rad) * cos_elev);
    const float az_rad = std::atan2(sin_az, cos_az);
    out.sun_azimuth_deg = az_rad * kRadToDeg;

    out.sun_direction = {
        std::cos(elev_rad) * std::sin(az_rad),
        std::sin(elev_rad),
        std::cos(elev_rad) * std::cos(az_rad),
    };
    out.moon_direction = {
        -out.sun_direction.x,
        std::max(0.12f, -out.sun_direction.y),
        -out.sun_direction.z,
    };

    const float blizzard = clampf(inputs.blizzard_intensity, 0.0f, 1.0f);
    const float day_blend = smoothstep(-4.0f, 10.0f, out.sun_elevation_deg);
    const float dusk_blend = smoothstep(-6.0f, 2.0f, out.sun_elevation_deg) *
                             (1.0f - smoothstep(2.0f, 14.0f, out.sun_elevation_deg));

    // Sun color temperature cools as it rises, warms near horizon
    out.sun_kelvin = 2400.0f + day_blend * 3600.0f - dusk_blend * 850.0f;
    out.sun_color = kelvin_to_rgb(out.sun_kelvin);
    out.sun_energy = day_blend * (1.35f - blizzard * 0.85f);

    out.moon_color = {0.58f, 0.72f, 0.96f};
    out.moon_energy = (1.0f - day_blend) * (0.28f - blizzard * 0.14f);

    const float rayleigh = compute_rayleigh_scatter(out.sun_elevation_deg, inputs.altitude_m);
    const float mie = compute_mie_haze(blizzard, out.sun_elevation_deg);

    const RgbColor night_zenith{0.025f, 0.045f, 0.095f};
    const RgbColor day_zenith{0.13f, 0.27f, 0.52f};
    const RgbColor storm_zenith{0.24f, 0.28f, 0.34f};

    const RgbColor night_horizon{0.07f, 0.11f, 0.19f};
    const RgbColor dusk_horizon{0.68f, 0.42f, 0.34f};
    const RgbColor day_horizon{0.58f, 0.70f, 0.84f};
    const RgbColor storm_horizon{0.46f, 0.51f, 0.57f};

    RgbColor base_zenith = lerp_rgb(night_zenith, day_zenith, day_blend);
    out.sky_zenith_color = lerp_rgb(base_zenith, storm_zenith, blizzard * 0.78f);

    RgbColor base_horizon = lerp_rgb(night_horizon, day_horizon, day_blend);
    base_horizon = lerp_rgb(base_horizon, dusk_horizon, dusk_blend * (1.0f - blizzard * 0.6f));
    out.sky_horizon_color = lerp_rgb(base_horizon, storm_horizon, mie * 0.75f);

    // Cold snap tints fog slightly cyan-blue
    const float cold_factor = smoothstep(-10.0f, -35.0f, inputs.ambient_temp_c);
    const RgbColor cold_tint{0.62f, 0.78f, 0.94f};
    out.fog_albedo = lerp_rgb(out.sky_horizon_color, cold_tint, cold_factor * 0.35f);

    out.fog_density = 0.006f + blizzard * 0.048f + rayleigh * 0.008f;
    out.volumetric_fog_density = 0.014f + blizzard * 0.072f + dusk_blend * 0.012f;
    out.aurora_visibility = compute_aurora_curve(out.sun_elevation_deg, blizzard);
    out.starfield_intensity = (1.0f - smoothstep(-8.0f, -1.0f, out.sun_elevation_deg)) *
                              (1.0f - blizzard * 0.9f);
    out.exposure_ev = 0.85f + day_blend * 0.25f - blizzard * 0.12f;
    out.shadow_normal_bias = 1.0f + (1.0f - day_blend) * 0.4f + blizzard * 0.25f;

    return out;
}

} // namespace droj::core::visual
