#include "droj_native_combat_anim_server.hpp"

#include <godot_cpp/core/class_db.hpp>

#include <algorithm>

namespace droj::native {

DrojNativeCombatAnimServer::DrojNativeCombatAnimServer() {
    combo_dag_.build_default_nordic_sword_dag();
}

void DrojNativeCombatAnimServer::_bind_methods() {
    godot::ClassDB::bind_method(
        godot::D_METHOD("queue_combo_input", "input_kind", "buffer_ttl_sec"),
        &DrojNativeCombatAnimServer::queue_combo_input,
        DEFVAL(0.18f));
    godot::ClassDB::bind_method(
        godot::D_METHOD("step_combo_fsm", "dt", "current_stamina"),
        &DrojNativeCombatAnimServer::step_combo_fsm);

    godot::ClassDB::bind_method(
        godot::D_METHOD("press_deflect"),
        &DrojNativeCombatAnimServer::press_deflect);
    godot::ClassDB::bind_method(
        godot::D_METHOD("release_deflect"),
        &DrojNativeCombatAnimServer::release_deflect);
    godot::ClassDB::bind_method(
        godot::D_METHOD("set_hyper_armor", "active", "poise_bonus"),
        &DrojNativeCombatAnimServer::set_hyper_armor,
        DEFVAL(40.0f));
    godot::ClassDB::bind_method(
        godot::D_METHOD("step_posture", "dt"),
        &DrojNativeCombatAnimServer::step_posture);
    godot::ClassDB::bind_method(
        godot::D_METHOD("resolve_incoming_strike", "hp_damage", "posture_damage", "poise_damage", "unblockable"),
        &DrojNativeCombatAnimServer::resolve_incoming_strike);

    godot::ClassDB::bind_method(
        godot::D_METHOD("solve_two_bone_ik", "root", "target", "pole", "upper_len", "lower_len"),
        &DrojNativeCombatAnimServer::solve_two_bone_ik);
    godot::ClassDB::bind_method(
        godot::D_METHOD("add_hit_recoil", "impulse"),
        &DrojNativeCombatAnimServer::add_hit_recoil);
    godot::ClassDB::bind_method(
        godot::D_METHOD("step_hit_recoil", "dt"),
        &DrojNativeCombatAnimServer::step_hit_recoil);
}

void DrojNativeCombatAnimServer::queue_combo_input(int input_kind, float buffer_ttl_sec) {
    const int k = std::clamp(input_kind, 0, 4);
    combo_dag_.queue_input(static_cast<droj::core::combat::CombatInputKind>(k), buffer_ttl_sec);
}

godot::Dictionary DrojNativeCombatAnimServer::step_combo_fsm(float dt, float current_stamina) {
    float stam = current_stamina;
    combo_dag_.step(dt, stam);

    godot::Dictionary d;
    d["node_id"] = static_cast<int>(combo_dag_.current_node_id());
    d["phase"] = static_cast<int>(combo_dag_.current_phase());
    d["hitbox_active"] = combo_dag_.is_hitbox_active();
    d["in_cancel_window"] = combo_dag_.is_in_cancel_window();
    d["anim_state"] = godot::String(combo_dag_.current_anim_name().c_str());
    d["remaining_stamina"] = stam;
    return d;
}

void DrojNativeCombatAnimServer::press_deflect() {
    posture_fsm_.press_guard_or_deflect();
}

void DrojNativeCombatAnimServer::release_deflect() {
    posture_fsm_.release_guard();
}

void DrojNativeCombatAnimServer::set_hyper_armor(bool active, float poise_bonus) {
    posture_fsm_.set_hyper_armor(active, poise_bonus);
}

void DrojNativeCombatAnimServer::step_posture(float dt) {
    posture_fsm_.step(dt);
}

godot::Dictionary DrojNativeCombatAnimServer::resolve_incoming_strike(
    float hp_damage, float posture_damage, float poise_damage, bool unblockable) {
    const auto res = posture_fsm_.resolve_incoming_strike({
        hp_damage, posture_damage, poise_damage, unblockable
    });
    godot::Dictionary d;
    d["outcome"] = static_cast<int>(res.outcome);
    d["hp_damage_taken"] = res.hp_damage_taken;
    d["defender_posture_delta"] = res.defender_posture_delta;
    d["attacker_posture_damage"] = res.attacker_posture_damage;
    d["riposte_opened"] = res.riposte_opened;
    d["hitstop_sec"] = res.hitstop_sec;
    d["current_hp"] = posture_fsm_.current_hp();
    d["current_posture"] = posture_fsm_.current_posture();
    return d;
}

godot::Dictionary DrojNativeCombatAnimServer::solve_two_bone_ik(
    const godot::Vector3& root,
    const godot::Vector3& target,
    const godot::Vector3& pole,
    float upper_len,
    float lower_len) const {
    const auto out = droj::core::animation::ProceduralCombatIkSolver::solve_two_bone_analytic(
        {root.x, root.y, root.z},
        {target.x, target.y, target.z},
        {pole.x, pole.y, pole.z},
        upper_len,
        lower_len);
    godot::Dictionary d;
    d["mid_joint"] = godot::Vector3(out.mid_joint.x, out.mid_joint.y, out.mid_joint.z);
    d["end_effector"] = godot::Vector3(out.end_effector.x, out.end_effector.y, out.end_effector.z);
    d["reached"] = out.reached;
    return d;
}

void DrojNativeCombatAnimServer::add_hit_recoil(const godot::Vector3& impulse) {
    ik_solver_.add_hit_recoil_impulse({impulse.x, impulse.y, impulse.z});
}

godot::Vector3 DrojNativeCombatAnimServer::step_hit_recoil(float dt) {
    ik_solver_.step_recoil_spring(dt);
    const auto r = ik_solver_.recoil_offset();
    return godot::Vector3(r.x, r.y, r.z);
}

} // namespace droj::native
