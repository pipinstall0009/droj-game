#pragma once

#include <cstdint>

namespace droj::core::visual {

struct RgbColor {
    float r{1.0f};
    float g{1.0f};
    float b{1.0f};
};

struct Vec3f {
    float x{0.0f};
    float y{0.0f};
    float z{0.0f};
};

struct AtmosphereInputs {
    float time_of_day_hours{10.5f};   // [0.0, 24.0)
    float blizzard_intensity{0.15f};  // [0.0, 1.0]
    float ambient_temp_c{-12.0f};     // [-45.0, +15.0]
    float latitude_deg{66.5f};        // Arctic circle default
    float altitude_m{120.0f};         // Elevation above sea level
};

struct AtmosphereFrameState {
    Vec3f sun_direction{0.0f, 1.0f, 0.0f};
    Vec3f moon_direction{0.0f, -1.0f, 0.0f};
    float sun_elevation_deg{0.0f};
    float sun_azimuth_deg{0.0f};
    float sun_kelvin{5600.0f};
    RgbColor sun_color{1.0f, 0.95f, 0.9f};
    float sun_energy{1.0f};
    RgbColor moon_color{0.62f, 0.74f, 0.96f};
    float moon_energy{0.0f};
    RgbColor sky_zenith_color{0.14f, 0.25f, 0.45f};
    RgbColor sky_horizon_color{0.58f, 0.70f, 0.84f};
    RgbColor fog_albedo{0.66f, 0.76f, 0.88f};
    float fog_density{0.012f};
    float volumetric_fog_density{0.024f};
    float aurora_visibility{0.0f};
    float exposure_ev{1.0f};
    float shadow_normal_bias{1.2f};
    float starfield_intensity{0.0f};
};

class NordicAtmosphereSolver {
public:
    NordicAtmosphereSolver() = default;

    [[nodiscard]] AtmosphereFrameState evaluate(const AtmosphereInputs& inputs) const noexcept;
    [[nodiscard]] static RgbColor kelvin_to_rgb(float kelvin) noexcept;
    [[nodiscard]] static RgbColor lerp_rgb(const RgbColor& a, const RgbColor& b, float t) noexcept;
    [[nodiscard]] static float compute_rayleigh_scatter(float elevation_deg, float altitude_m) noexcept;
    [[nodiscard]] static float compute_mie_haze(float blizzard, float elevation_deg) noexcept;
    [[nodiscard]] static float compute_aurora_curve(float sun_elevation_deg, float blizzard) noexcept;
};

} // namespace droj::core::visual
