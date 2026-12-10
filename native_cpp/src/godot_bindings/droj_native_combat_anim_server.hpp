#pragma once

#include "droj/core/combo_dag_and_buffer.hpp"
#include "droj/core/lockon_and_telegraph_ai.hpp"
#include "droj/core/posture_and_deflect_fsm.hpp"
#include "droj/core/procedural_combat_ik.hpp"
#include "droj/core/swept_melee_collision.hpp"

#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/vector3.hpp>

namespace droj::native {

class DrojNativeCombatAnimServer : public godot::Node {
    GDCLASS(DrojNativeCombatAnimServer, godot::Node)

public:
    DrojNativeCombatAnimServer();
    ~DrojNativeCombatAnimServer() override = default;

    void queue_combo_input(int input_kind, float buffer_ttl_sec = 0.18f);
    [[nodiscard]] godot::Dictionary step_combo_fsm(float dt, float current_stamina);

    void press_deflect();
    void release_deflect();
    void set_hyper_armor(bool active, float poise_bonus = 40.0f);
    void step_posture(float dt);
    [[nodiscard]] godot::Dictionary resolve_incoming_strike(
        float hp_damage, float posture_damage, float poise_damage, bool unblockable);

    [[nodiscard]] godot::Dictionary solve_two_bone_ik(
        const godot::Vector3& root,
        const godot::Vector3& target,
        const godot::Vector3& pole,
        float upper_len,
        float lower_len) const;

    void add_hit_recoil(const godot::Vector3& impulse);
    [[nodiscard]] godot::Vector3 step_hit_recoil(float dt);

protected:
    static void _bind_methods();

private:
    droj::core::combat::ComboDagAndBuffer combo_dag_{};
    droj::core::combat::PostureAndDeflectFsm posture_fsm_{};
    droj::core::animation::ProceduralCombatIkSolver ik_solver_{};
    droj::core::combat::SweptMeleeCollisionSolver swept_solver_{};
    droj::core::combat::LockOnAndTelegraphSystem lockon_sys_{};
};

} // namespace droj::native
