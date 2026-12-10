#include "godot_bindings/droj_native_combat_server.hpp"

#include <godot_cpp/core/class_db.hpp>
#include <algorithm>

namespace droj::native {

void DrojNativeCombatServer::reset_combat() {
    _combat.reset();
}

void DrojNativeCombatServer::queue_combat_input(int action_type, float buffer_window_sec) {
    const auto act = static_cast<droj::core::combat::CombatActionType>(std::clamp(action_type, 0, 4));
    _combat.queue_input(act, buffer_window_sec);
}

void DrojNativeCombatServer::step_combat(float dt_sec) {
    _combat.step(dt_sec);
}

godot::Dictionary DrojNativeCombatServer::resolve_hit(float raw_damage, float poise_damage, float crit_chance, int64_t rng_seed) {
    const auto res = _combat.resolve_incoming_hit(
        raw_damage, poise_damage, crit_chance, static_cast<std::uint64_t>(rng_seed));

    godot::Dictionary out;
    out["landed"] = res.landed;
    out["parried"] = res.parried;
    out["evaded_by_iframes"] = res.evaded_by_iframes;
    out["triggered_stagger"] = res.triggered_stagger;
    out["is_critical"] = res.is_critical;
    out["final_damage"] = res.final_damage;
    out["poise_damage"] = res.poise_damage;
    return out;
}

godot::Dictionary DrojNativeCombatServer::get_combat_state() const {
    godot::Dictionary out;
    out["phase"] = static_cast<int>(_combat.current_phase());
    out["combo_step"] = static_cast<int>(_combat.combo_step());
    out["combo_multiplier"] = _combat.combo_damage_multiplier();
    out["poise"] = _combat.current_poise();
    out["is_invulnerable"] = _combat.is_invulnerable();
    out["is_parry_active"] = _combat.is_parry_active();
    return out;
}

void DrojNativeCombatServer::push_frame_budget(int64_t frame_idx, float total_ms, float ai_ms, float physics_ms, float chunk_ms) {
    _telemetry.push_frame_sample({
        static_cast<std::uint64_t>(frame_idx),
        total_ms, ai_ms, physics_ms, chunk_ms
    });
}

godot::Dictionary DrojNativeCombatServer::get_telemetry_percentiles() const {
    const auto rep = _telemetry.compute_percentiles();
    godot::Dictionary out;
    out["p50_ms"] = rep.p50_ms;
    out["p95_ms"] = rep.p95_ms;
    out["p99_ms"] = rep.p99_ms;
    out["max_ms"] = rep.max_ms;
    out["sample_count"] = static_cast<int64_t>(rep.sample_count);
    return out;
}

void DrojNativeCombatServer::record_replay_frame(int32_t tick, float move_x, float move_z, float aim_x, float aim_z, int action_mask) {
    _telemetry.record_input({
        static_cast<std::uint32_t>(tick),
        move_x, move_z, aim_x, aim_z,
        static_cast<std::uint8_t>(action_mask & 0xFF)
    });
}

godot::PackedByteArray DrojNativeCombatServer::export_replay_bytes() const {
    const auto bytes = _telemetry.serialize_replay_binary();
    godot::PackedByteArray arr;
    arr.resize(static_cast<int64_t>(bytes.size()));
    for (std::size_t i = 0; i < bytes.size(); ++i) {
        arr.set(static_cast<int64_t>(i), bytes[i]);
    }
    return arr;
}

bool DrojNativeCombatServer::import_replay_bytes(const godot::PackedByteArray& bytes) {
    std::vector<std::uint8_t> raw(static_cast<std::size_t>(bytes.size()));
    for (int64_t i = 0; i < bytes.size(); ++i) {
        raw[static_cast<std::size_t>(i)] = bytes[i];
    }
    return _telemetry.deserialize_replay_binary(raw);
}

void DrojNativeCombatServer::_bind_methods() {
    using namespace godot;
    ClassDB::bind_method(D_METHOD("reset_combat"), &DrojNativeCombatServer::reset_combat);
    ClassDB::bind_method(D_METHOD("queue_combat_input", "action_type", "buffer_window_sec"), &DrojNativeCombatServer::queue_combat_input);
    ClassDB::bind_method(D_METHOD("step_combat", "dt_sec"), &DrojNativeCombatServer::step_combat);
    ClassDB::bind_method(D_METHOD("resolve_hit", "raw_damage", "poise_damage", "crit_chance", "rng_seed"), &DrojNativeCombatServer::resolve_hit);
    ClassDB::bind_method(D_METHOD("get_combat_state"), &DrojNativeCombatServer::get_combat_state);
    ClassDB::bind_method(D_METHOD("push_frame_budget", "frame_idx", "total_ms", "ai_ms", "physics_ms", "chunk_ms"), &DrojNativeCombatServer::push_frame_budget);
    ClassDB::bind_method(D_METHOD("get_telemetry_percentiles"), &DrojNativeCombatServer::get_telemetry_percentiles);
    ClassDB::bind_method(D_METHOD("record_replay_frame", "tick", "move_x", "move_z", "aim_x", "aim_z", "action_mask"), &DrojNativeCombatServer::record_replay_frame);
    ClassDB::bind_method(D_METHOD("export_replay_bytes"), &DrojNativeCombatServer::export_replay_bytes);
    ClassDB::bind_method(D_METHOD("import_replay_bytes", "bytes"), &DrojNativeCombatServer::import_replay_bytes);
}

} // namespace droj::native
