#include "droj_native_av_server.hpp"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/color.hpp>

#include <algorithm>
#include <vector>

namespace droj::native {

void DrojNativeAvServer::_bind_methods() {
    godot::ClassDB::bind_method(
        godot::D_METHOD("evaluate_atmosphere", "time_of_day_hours", "blizzard_intensity", "ambient_temp_c", "latitude_deg", "altitude_m"),
        &DrojNativeAvServer::evaluate_atmosphere,
        DEFVAL(66.5f),
        DEFVAL(120.0f));

    godot::ClassDB::bind_method(
        godot::D_METHOD("set_foley_sample_rate", "sample_rate_hz"),
        &DrojNativeAvServer::set_foley_sample_rate);
    godot::ClassDB::bind_method(
        godot::D_METHOD("trigger_foley_event", "event_type", "intensity", "pan", "pitch_scale", "seed"),
        &DrojNativeAvServer::trigger_foley_event,
        DEFVAL(1.0f),
        DEFVAL(0.0f),
        DEFVAL(1.0f),
        DEFVAL(1337));
    godot::ClassDB::bind_method(
        godot::D_METHOD("synthesize_foley_stereo", "frame_count"),
        &DrojNativeAvServer::synthesize_foley_stereo);
    godot::ClassDB::bind_method(
        godot::D_METHOD("get_active_foley_voices"),
        &DrojNativeAvServer::get_active_foley_voices);

    godot::ClassDB::bind_method(
        godot::D_METHOD("spawn_vfx_burst", "kind", "origin", "direction", "count", "speed_min", "speed_max", "lifetime_sec", "seed"),
        &DrojNativeAvServer::spawn_vfx_burst,
        DEFVAL(42));
    godot::ClassDB::bind_method(
        godot::D_METHOD("step_vfx_field", "dt", "wind", "ground_y"),
        &DrojNativeAvServer::step_vfx_field,
        DEFVAL(0.0f));
    godot::ClassDB::bind_method(
        godot::D_METHOD("get_vfx_positions_flat"),
        &DrojNativeAvServer::get_vfx_positions_flat);
    godot::ClassDB::bind_method(
        godot::D_METHOD("get_vfx_alive_count"),
        &DrojNativeAvServer::get_vfx_alive_count);

    godot::ClassDB::bind_method(
        godot::D_METHOD("select_lod_hysteresis", "current_lod", "distance_m", "lod0_max", "lod1_max", "lod2_max", "cull_max"),
        &DrojNativeAvServer::select_lod_hysteresis,
        DEFVAL(14.0f),
        DEFVAL(34.0f),
        DEFVAL(75.0f),
        DEFVAL(130.0f));
}

godot::Dictionary DrojNativeAvServer::evaluate_atmosphere(
    float time_of_day_hours,
    float blizzard_intensity,
    float ambient_temp_c,
    float latitude_deg,
    float altitude_m) const {
    const auto st = atmosphere_solver_.evaluate({
        time_of_day_hours,
        blizzard_intensity,
        ambient_temp_c,
        latitude_deg,
        altitude_m,
    });

    godot::Dictionary d;
    d["sun_direction"] = godot::Vector3(st.sun_direction.x, st.sun_direction.y, st.sun_direction.z);
    d["moon_direction"] = godot::Vector3(st.moon_direction.x, st.moon_direction.y, st.moon_direction.z);
    d["sun_elevation_deg"] = st.sun_elevation_deg;
    d["sun_kelvin"] = st.sun_kelvin;
    d["sun_color"] = godot::Color(st.sun_color.r, st.sun_color.g, st.sun_color.b);
    d["sun_energy"] = st.sun_energy;
    d["moon_color"] = godot::Color(st.moon_color.r, st.moon_color.g, st.moon_color.b);
    d["moon_energy"] = st.moon_energy;
    d["sky_zenith_color"] = godot::Color(st.sky_zenith_color.r, st.sky_zenith_color.g, st.sky_zenith_color.b);
    d["sky_horizon_color"] = godot::Color(st.sky_horizon_color.r, st.sky_horizon_color.g, st.sky_horizon_color.b);
    d["fog_albedo"] = godot::Color(st.fog_albedo.r, st.fog_albedo.g, st.fog_albedo.b);
    d["fog_density"] = st.fog_density;
    d["volumetric_fog_density"] = st.volumetric_fog_density;
    d["aurora_visibility"] = st.aurora_visibility;
    d["starfield_intensity"] = st.starfield_intensity;
    d["exposure_ev"] = st.exposure_ev;
    d["shadow_normal_bias"] = st.shadow_normal_bias;
    return d;
}

void DrojNativeAvServer::set_foley_sample_rate(float sample_rate_hz) {
    foley_synth_.set_sample_rate(sample_rate_hz);
}

void DrojNativeAvServer::trigger_foley_event(
    int event_type,
    float intensity,
    float pan,
    float pitch_scale,
    int seed) {
    const int clamped_type = std::clamp(event_type, 0, 7);
    foley_synth_.trigger_event(
        static_cast<droj::core::audio::FoleyEventType>(clamped_type),
        intensity,
        pan,
        pitch_scale,
        static_cast<std::uint32_t>(seed));
}

godot::PackedFloat32Array DrojNativeAvServer::synthesize_foley_stereo(int frame_count) {
    const std::uint32_t n = static_cast<std::uint32_t>(std::clamp(frame_count, 0, 4096));
    godot::PackedFloat32Array out;
    if (n == 0u) {
        return out;
    }
    std::vector<float> left(n, 0.0f);
    std::vector<float> right(n, 0.0f);
    foley_synth_.render_stereo(left.data(), right.data(), n);

    out.resize(static_cast<int>(n * 2u));
    float* dst = out.ptrw();
    for (std::uint32_t i = 0; i < n; ++i) {
        dst[i * 2u] = left[i];
        dst[i * 2u + 1u] = right[i];
    }
    return out;
}

int DrojNativeAvServer::get_active_foley_voices() const {
    return static_cast<int>(foley_synth_.active_voice_count());
}

void DrojNativeAvServer::spawn_vfx_burst(
    int kind,
    const godot::Vector3& origin,
    const godot::Vector3& direction,
    int count,
    float speed_min,
    float speed_max,
    float lifetime_sec,
    int seed) {
    const int clamped_kind = std::clamp(kind, 0, 4);
    vfx_field_.spawn_burst({
        static_cast<droj::core::vfx::ParticleKind>(clamped_kind),
        origin.x, origin.y, origin.z,
        direction.x, direction.y, direction.z,
        static_cast<std::uint32_t>(std::clamp(count, 0, 512)),
        speed_min,
        speed_max,
        0.75f,
        lifetime_sec,
        static_cast<std::uint32_t>(seed),
    });
}

void DrojNativeAvServer::step_vfx_field(float dt, const godot::Vector3& wind, float ground_y) {
    vfx_field_.step(dt, wind.x, wind.y, wind.z, ground_y);
}

godot::PackedFloat32Array DrojNativeAvServer::get_vfx_positions_flat() const {
    std::vector<float> xyz;
    vfx_field_.copy_packed_positions(xyz);
    godot::PackedFloat32Array out;
    out.resize(static_cast<int>(xyz.size()));
    if (!xyz.empty()) {
        std::copy(xyz.begin(), xyz.end(), out.ptrw());
    }
    return out;
}

int DrojNativeAvServer::get_vfx_alive_count() const {
    return static_cast<int>(vfx_field_.alive_count());
}

int DrojNativeAvServer::select_lod_hysteresis(
    int current_lod,
    float distance_m,
    float lod0_max,
    float lod1_max,
    float lod2_max,
    float cull_max) const {
    const droj::core::visual::LodThresholds thresholds{
        lod0_max, lod1_max, lod2_max, cull_max, 2.5f
    };
    return static_cast<int>(lod_budgeter_.select_lod_with_hysteresis(
        static_cast<std::uint8_t>(std::clamp(current_lod, 0, 255)),
        distance_m,
        thresholds));
}

} // namespace droj::native
