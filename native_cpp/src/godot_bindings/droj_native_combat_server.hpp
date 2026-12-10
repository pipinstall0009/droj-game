#pragma once

#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>

#include "droj/core/combat_frame_engine.hpp"
#include "droj/core/telemetry_replay.hpp"

namespace droj::native {

/// GDExtension боевой сервер и профилировщик телеметрии (Frame-Exact Combat + Replay CRC32).
class DrojNativeCombatServer : public godot::Node {
    GDCLASS(DrojNativeCombatServer, godot::Node)

public:
    DrojNativeCombatServer() = default;
    ~DrojNativeCombatServer() override = default;

    void reset_combat();
    void queue_combat_input(int action_type, float buffer_window_sec);
    void step_combat(float dt_sec);

    [[nodiscard]] godot::Dictionary resolve_hit(float raw_damage, float poise_damage, float crit_chance, int64_t rng_seed);
    [[nodiscard]] godot::Dictionary get_combat_state() const;

    void push_frame_budget(int64_t frame_idx, float total_ms, float ai_ms, float physics_ms, float chunk_ms);
    [[nodiscard]] godot::Dictionary get_telemetry_percentiles() const;

    void record_replay_frame(int32_t tick, float move_x, float move_z, float aim_x, float aim_z, int action_mask);
    [[nodiscard]] godot::PackedByteArray export_replay_bytes() const;
    bool import_replay_bytes(const godot::PackedByteArray& bytes);

protected:
    static void _bind_methods();

private:
    droj::core::combat::CombatFrameEngine _combat;
    droj::core::telemetry::TelemetryAndReplayRecorder _telemetry{512u};
};

} // namespace droj::native
