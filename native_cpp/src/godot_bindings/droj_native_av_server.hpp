#pragma once

#include "droj/core/audio_foley_synth.hpp"
#include "droj/core/lighting_atmosphere.hpp"
#include "droj/core/lod_and_culling_grid.hpp"
#include "droj/core/vfx_particle_field.hpp"

#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/vector3.hpp>

namespace droj::native {

class DrojNativeAvServer : public godot::Node {
    GDCLASS(DrojNativeAvServer, godot::Node)

public:
    DrojNativeAvServer() = default;
    ~DrojNativeAvServer() override = default;

    [[nodiscard]] godot::Dictionary evaluate_atmosphere(
        float time_of_day_hours,
        float blizzard_intensity,
        float ambient_temp_c,
        float latitude_deg = 66.5f,
        float altitude_m = 120.0f) const;

    void set_foley_sample_rate(float sample_rate_hz);
    void trigger_foley_event(
        int event_type,
        float intensity = 1.0f,
        float pan = 0.0f,
        float pitch_scale = 1.0f,
        int seed = 1337);
    [[nodiscard]] godot::PackedFloat32Array synthesize_foley_stereo(int frame_count);
    [[nodiscard]] int get_active_foley_voices() const;

    void spawn_vfx_burst(
        int kind,
        const godot::Vector3& origin,
        const godot::Vector3& direction,
        int count,
        float speed_min,
        float speed_max,
        float lifetime_sec,
        int seed = 42);
    void step_vfx_field(float dt, const godot::Vector3& wind, float ground_y = 0.0f);
    [[nodiscard]] godot::PackedFloat32Array get_vfx_positions_flat() const;
    [[nodiscard]] int get_vfx_alive_count() const;

    [[nodiscard]] int select_lod_hysteresis(
        int current_lod,
        float distance_m,
        float lod0_max = 14.0f,
        float lod1_max = 34.0f,
        float lod2_max = 75.0f,
        float cull_max = 130.0f) const;

protected:
    static void _bind_methods();

private:
    droj::core::visual::NordicAtmosphereSolver atmosphere_solver_{};
    droj::core::audio::FoleyModalSynthesizer foley_synth_{44100.0f};
    droj::core::vfx::ParticleFieldSimulator vfx_field_{2048u};
    droj::core::visual::LodAndLightBudgeter lod_budgeter_{};
};

} // namespace droj::native
