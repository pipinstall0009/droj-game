#pragma once

#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <godot_cpp/variant/vector3.hpp>

#include "droj/core/ecs_registry.hpp"
#include "droj/core/flow_field_nav.hpp"
#include "droj/core/goap_utility_ai.hpp"

#include <memory>
#include <vector>

namespace droj::native {

/// GDExtension AI-директор: управляет ECS-реестром врагов, 64-битным GOAP-планировщиком,
/// Utility AI оценкой тактик и векторным Flow-Field с локальным уклонением.
class DrojNativeAiDirector : public godot::Node {
    GDCLASS(DrojNativeAiDirector, godot::Node)

public:
    DrojNativeAiDirector();
    ~DrojNativeAiDirector() override = default;

    void configure_flow_field(int width, int height, float cell_size, godot::Vector2 origin);
    void set_navigation_obstacle(int gx, int gy, bool blocked);
    void update_flow_target(godot::Vector3 player_world_pos);
    [[nodiscard]] godot::Vector2 sample_flow_direction(godot::Vector3 agent_world_pos) const;

    void clear_agents();
    void upsert_agent(int32_t id, godot::Vector3 pos, godot::Vector3 vel, float radius, float max_speed);
    [[nodiscard]] godot::Vector2 compute_steering_velocity(int32_t agent_id, godot::Vector2 preferred_dir) const;

    void register_goap_action(
        int32_t action_id,
        godot::String name,
        float cost,
        int64_t pre_vals,
        int64_t pre_mask,
        int64_t eff_vals,
        int64_t eff_mask);
    [[nodiscard]] godot::Dictionary plan_goap(
        int64_t start_vals,
        int64_t start_mask,
        int64_t goal_vals,
        int64_t goal_mask) const;

    [[nodiscard]] godot::String evaluate_squad_tactic(
        float health_ratio,
        float distance_to_player,
        float frost_level,
        int nearby_allies) const;

protected:
    static void _bind_methods();

private:
    droj::core::ecs::Registry _ecs;
    std::unique_ptr<droj::core::nav::FlowFieldNav> _flow_nav;
    droj::core::ai::GoapPlanner _goap;
    droj::core::ai::UtilityEvaluator _utility;
    std::vector<droj::core::nav::CrowdAgent> _agents;
};

} // namespace droj::native
