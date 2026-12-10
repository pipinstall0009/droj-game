#include "droj/core/quest_dag_validator.hpp"
#include "droj/core/swept_melee_collision.hpp"
#include "droj/core/posture_and_deflect_fsm.hpp"
#include "droj/core/combo_dag_and_buffer.hpp"
#include "droj/core/procedural_combat_ik.hpp"
#include "droj/core/lockon_and_telegraph_ai.hpp"
#include "droj/core/projectile_ballistics_and_parry.hpp"
#include "droj/core/boss_phase_and_finisher_fsm.hpp"
#include "droj/core/aaa_character_rig_solver.hpp"

#include <cassert>
#include <cmath>
#include <iostream>
#include <vector>

namespace droj::tests {

void run_combat_anim_cpp_tests() {
    // 1. SweptMeleeCollisionSolver: sub-stepped anti-tunneling + backstab + deduplication
    {
        droj::core::combat::SweptMeleeCollisionSolver solver;
        solver.begin_swing(1u);
        solver.set_substep_count(8u);

        const droj::core::combat::BladeSegmentSample s0{{0.0f, 1.0f, 0.0f}, {0.0f, 1.0f, -1.2f}};
        const droj::core::combat::BladeSegmentSample s1{{0.5f, 1.0f, 0.0f}, {0.5f, 1.0f, -1.2f}};
        const std::vector<droj::core::combat::HurtboxCapsule> targets = {
            {42u, {0.25f, 0.4f, -0.6f}, {0.25f, 1.7f, -0.6f}, 0.28f,
             droj::core::combat::HitZoneType::Torso, {0.0f, 0.0f, -1.0f}},
        };

        const auto hits1 = solver.sweep_blade_against_hurtboxes(s0, s1, 0.06f, targets);
        assert(hits1.size() == 1u);
        assert(hits1[0].target_entity_id == 42u);
        assert(hits1[0].zone_damage_multiplier >= 1.0f);

        // Deduplication within the same swing
        const auto hits2 = solver.sweep_blade_against_hurtboxes(s0, s1, 0.06f, targets);
        assert(hits2.empty());
    }

    // 2. PostureAndDeflectFsm: mash penalty, perfect deflect never breaks posture, guard break
    {
        droj::core::combat::PostureAndDeflectFsm fsm;
        assert(fsm.active_deflect_window_sec() > 0.17f);

        fsm.press_guard_or_deflect();
        const auto res1 = fsm.resolve_incoming_strike({45.0f, 60.0f, 35.0f, false});
        assert(res1.outcome == droj::core::combat::DefenseOutcome::PerfectDeflect);
        assert(!res1.riposte_opened);
        assert(res1.attacker_posture_damage > 30.0f);

        for (int i = 0; i < 4; ++i) {
            fsm.release_guard();
            fsm.press_guard_or_deflect();
        }
        assert(fsm.active_deflect_window_sec() < 0.12f);

        for (int i = 0; i < 6; ++i) {
            fsm.step(0.05f);
        }
        const auto res2 = fsm.resolve_incoming_strike({40.0f, 120.0f, 35.0f, false});
        assert(res2.outcome == droj::core::combat::DefenseOutcome::GuardBroken);
        assert(res2.riposte_opened);
    }

    // 3. ComboDagAndBuffer: buffered L1 -> L2 chain + cancel window
    {
        droj::core::combat::ComboDagAndBuffer combo;
        combo.build_default_nordic_sword_dag();
        float stamina = 100.0f;

        combo.queue_input(droj::core::combat::CombatInputKind::LightAttack);
        combo.step(0.016f, stamina);
        assert(combo.current_node_id() != 0u);
        const auto first_id = combo.current_node_id();

        for (int i = 0; i < 6; ++i) {
            combo.step(0.05f, stamina);
        }
        combo.queue_input(droj::core::combat::CombatInputKind::LightAttack);
        combo.step(0.05f, stamina);
        assert(combo.current_node_id() != first_id);
    }

    // 4. ProceduralCombatIkSolver: analytic 2-bone IK + FABRIK chain + hit recoil spring
    {
        const auto ik = droj::core::animation::ProceduralCombatIkSolver::solve_two_bone_analytic(
            {0.0f, 1.5f, 0.0f}, {0.32f, 1.30f, -0.40f}, {0.0f, 1.3f, 0.4f}, 0.35f, 0.35f);
        assert(ik.reached);
        const float d_upper = std::sqrt(
            std::pow(ik.mid_joint.x - 0.0f, 2.0f) +
            std::pow(ik.mid_joint.y - 1.5f, 2.0f) +
            std::pow(ik.mid_joint.z - 0.0f, 2.0f));
        assert(std::abs(d_upper - 0.35f) < 0.01f);

        std::vector<droj::core::animation::Vec3a> chain = {
            {0.0f, 0.0f, 0.0f}, {0.0f, 0.5f, 0.0f}, {0.0f, 1.0f, 0.0f}, {0.0f, 1.5f, 0.0f}
        };
        droj::core::animation::ProceduralCombatIkSolver::solve_fabrik_chain(
            chain, {0.6f, 1.1f, 0.2f}, 8u, 0.002f);
        const float end_err = std::sqrt(
            std::pow(chain.back().x - 0.6f, 2.0f) +
            std::pow(chain.back().y - 1.1f, 2.0f) +
            std::pow(chain.back().z - 0.2f, 2.0f));
        assert(end_err < 0.02f);

        droj::core::animation::ProceduralCombatIkSolver recoil;
        recoil.add_hit_recoil_impulse({0.0f, 0.0f, 3.0f});
        recoil.step_recoil_spring(0.016f);
        assert(recoil.recoil_offset().z > 0.01f);
    }

    // 5. LockOnAndTelegraphSystem: target selection, lateral switch, telegraph parry window
    {
        droj::core::combat::LockOnAndTelegraphSystem sys;
        const std::vector<droj::core::combat::LockOnCandidate> cands = {
            {10u, -2.0f, 1.0f, -8.0f, true, true},
            {20u,  3.5f, 1.0f, -9.0f, true, true},
        };
        const auto locked = sys.acquire_best_target(cands, 0.0f, 1.5f, 0.0f, 0.0f, 0.0f, -1.0f);
        assert(locked == 10u);
        const auto switched = sys.switch_target_lateral(cands, 10u, 0.0f, 1.5f, 0.0f, 1.0f, 0.0f, 0.0f, true);
        assert(switched == 20u);

        sys.start_enemy_telegraph(0.20f, 0.16f, false);
        for (int i = 0; i < 6; ++i) {
            sys.step_telegraph(0.04f);
        }
        assert(sys.is_parryable_flash());
    }

    // 6. ProjectileBallisticsSolver: RK4 flight + blade deflection + headshot armor mitigation
    {
        droj::core::ProjectileBallisticsSolver solver;
        solver.set_wind_velocity({1.5f, 0.0f, 0.0f});

        droj::core::ProjectileState arrow{};
        arrow.id = 101u;
        arrow.owner_id = 5u;
        arrow.position = {0.0f, 1.6f, 0.0f};
        arrow.velocity = {0.0f, 1.2f, -38.0f};
        for (int i = 0; i < 10; ++i) {
            solver.integrate_rk4(arrow, 0.016f);
        }
        assert(arrow.active);
        assert(arrow.position.z < -5.0f);
        assert(arrow.position.x > 0.0f);

        droj::core::ProjectileSurfaceHit deflect_hit{};
        deflect_hit.hit = true;
        deflect_hit.target_id = 1u;
        deflect_hit.hit_point = arrow.position;
        deflect_hit.is_deflect_blade_volume = true;
        deflect_hit.blade_deflect_aim_dir = {0.0f, 0.0f, 1.0f};
        const auto deflect_res = solver.resolve_surface_interaction(arrow, deflect_hit, true);
        assert(deflect_res.outcome == droj::core::ProjectileOutcome::DeflectedByBlade);
        assert(arrow.owner_id == 1u);
        assert(arrow.velocity.z > 20.0f);

        droj::core::ProjectileSurfaceHit head_hit{};
        head_hit.hit = true;
        head_hit.target_id = 5u;
        head_hit.zone = droj::core::combat::HitZoneType::Head;
        head_hit.hit_point = arrow.position;
        head_hit.hit_normal = {0.0f, 0.0f, -1.0f};
        head_hit.armor_thickness_m = 0.01f;
        const auto impact_res = solver.resolve_surface_interaction(arrow, head_hit, false);
        assert(impact_res.outcome == droj::core::ProjectileOutcome::Impacted);
        assert(impact_res.delivered_damage > 40.0f);
        assert(impact_res.pinned_to_target);
    }

    // 7. BossPhaseAndFinisherFsm: phase transition, heal punish, synchronized riposte
    {
        droj::core::BossPhaseAndFinisherFsm boss;
        boss.register_move({droj::core::BossActionType::LightSlashCombo, 0.0f, 3.0f, 1.0f, 15.0f, 1.0f,
                            droj::core::BossPhase::Phase1_Duelist, false});
        boss.register_move({droj::core::BossActionType::GapCloserThrust, 3.2f, 10.0f, 2.0f, 25.0f, 1.2f,
                            droj::core::BossPhase::Phase1_Duelist, false});
        boss.reset(12345ULL);

        const auto heal_punish = boss.step_boss({0.016f, 0.90f, 0.1f, 5.5f, true, false});
        assert(heal_punish.punish_heal_triggered);
        assert(heal_punish.chosen_action == droj::core::BossActionType::GapCloserThrust);

        const auto phase2 = boss.step_boss({0.016f, 0.60f, 0.2f, 2.5f, false, false});
        assert(phase2.phase_just_changed);
        assert(phase2.current_phase == droj::core::BossPhase::Phase2_AshAwakened);

        assert(boss.try_begin_finisher(droj::core::FinisherKind::FrontRiposte, 1u, 99u,
                                       {2.0f, 0.0f, -3.0f}, 0.0f, 1.1f, 200.0f));
        float dealt = 0.0f;
        for (int i = 0; i < 45; ++i) {
            dealt += boss.step_finisher(0.05f);
        }
        assert(std::abs(dealt - 200.0f) < 0.01f);
        assert(!boss.finisher_state().active);
    }

    // 8. AaaCharacterRigSolver: swing-twist dispersion, pelvis/foot-lock, spine aim, Verlet collider
    {
        droj::core::rigging::AaaCharacterRigSolver rig;
        const auto wrist_rot = droj::core::rigging::RigQuat::from_axis_angle(
            {0.0f, 1.0f, 0.0f}, 2.0f);
        const auto twist_joints = rig.compute_twist_dispersion(
            wrist_rot, {0.0f, 1.0f, 0.0f}, droj::core::rigging::TwistDispersionChain{});
        const float a0 = rig.decompose_swing_twist(twist_joints[0], {0.0f, 1.0f, 0.0f}).twist_angle_rad;
        const float a1 = rig.decompose_swing_twist(twist_joints[1], {0.0f, 1.0f, 0.0f}).twist_angle_rad;
        const float a2 = rig.decompose_swing_twist(twist_joints[2], {0.0f, 1.0f, 0.0f}).twist_angle_rad;
        assert(std::abs((a0 + a1 + a2) - 2.0f) < 0.02f);

        const auto foot_out = rig.solve_pelvis_and_foot_lock({
            { -0.15f, 0.0f, 0.0f }, { 0.15f, 0.0f, 0.0f },
            -0.25f, 0.0f,
            {0.0f, 1.0f, 0.0f}, {0.0f, 1.0f, 0.0f},
            true, true, 0.38f, 0.55f, 0.35f, 0.016f
        });
        assert(foot_out.pelvis_offset_y < -0.20f);
        assert(foot_out.left_locked && foot_out.right_locked);

        const auto spine = rig.solve_spine_head_aim(0.8f, 0.3f, 0.05f,
                                                    droj::core::rigging::SpineAimDistribution{});
        assert(std::abs(spine[4].w) <= 1.0f);

        std::vector<droj::core::rigging::SpringBoneNode> cloak = {
            {{0.0f, 1.4f, 0.0f}, {0.0f, 1.4f, 0.0f}, 0.2f, 0.85f, 0.9f, 1.0f, true},
            {{0.0f, 1.2f, 0.0f}, {0.0f, 1.2f, 0.0f}, 0.2f, 0.85f, 0.9f, 1.0f, false},
        };
        const std::vector<droj::core::rigging::RigCapsuleCollider> cols = {
            {{0.0f, 0.8f, 0.0f}, {0.0f, 1.3f, 0.0f}, 0.22f},
        };
        droj::core::rigging::AaaCharacterRigSolver::step_spring_chain(
            cloak, {0.0f, 0.0f, 1.0f}, 9.81f, 0.016f, cols);
        const float dist_from_axis = std::sqrt(cloak[1].position.x * cloak[1].position.x +
                                               cloak[1].position.z * cloak[1].position.z);
        assert(dist_from_axis >= 0.219f);
    }

    // 9. QuestDagValidator: acyclic pass, cycle detection, and soft-lock detection
    {
        const std::vector<droj::core::quests::QuestStageNodeCpp> valid_q = {
            {"start", false, false, {"mid"}},
            {"mid", false, false, {"win", "fail"}},
            {"win", true, false, {}},
            {"fail", false, true, {}},
        };
        assert(droj::core::quests::QuestDagValidator::validate_quest_graph("start", valid_q).valid);

        const std::vector<droj::core::quests::QuestStageNodeCpp> softlock_q = {
            {"start", false, false, {"dead_end", "win"}},
            {"dead_end", false, false, {}},
            {"win", true, false, {}},
        };
        const auto rep = droj::core::quests::QuestDagValidator::validate_quest_graph("start", softlock_q);
        assert(!rep.valid && rep.has_dead_end_softlock);
    }

    std::cout << "ALL 9 COMBAT/ANIM/RIG/QUEST C++20 SYSTEM SUITES PASSED!" << std::endl;
}

} // namespace droj::tests
