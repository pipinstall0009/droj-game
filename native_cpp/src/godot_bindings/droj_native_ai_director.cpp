#include "godot_bindings/droj_native_ai_director.hpp"

#include <godot_cpp/core/class_db.hpp>

namespace droj::native {

DrojNativeAiDirector::DrojNativeAiDirector()
    : _flow_nav(std::make_unique<droj::core::nav::FlowFieldNav>(64, 64, 2.5f, droj::core::nav::Vec2f{-80.0f, -80.0f})) {
    using namespace droj::core::ai;

    // Предустановленные тактики отряда для Utility AI
    UtilityAction flank{"flank", 1u, 1.15f, {
        {"health", CurveType::Linear, 0.0f, 1.0f, 1.0f, 1.0f, 0.5f},
        {"distance", CurveType::Inverse, 0.0f, 20.0f, 1.0f, 1.5f, 0.5f},
    }};
    UtilityAction retreat{"retreat_to_fire", 2u, 1.25f, {
        {"health", CurveType::Inverse, 0.0f, 1.0f, 1.0f, 2.2f, 0.5f},
        {"frost", CurveType::Quadratic, 0.0f, 1.0f, 1.0f, 1.8f, 0.5f},
    }};
    UtilityAction ambush{"frost_ambush", 3u, 1.10f, {
        {"allies", CurveType::Logistic, 0.0f, 6.0f, 1.2f, 1.0f, 0.45f},
    }};

    _utility.add_action(std::move(flank));
    _utility.add_action(std::move(retreat));
    _utility.add_action(std::move(ambush));
}

void DrojNativeAiDirector::configure_flow_field(int width, int height, float cell_size, godot::Vector2 origin) {
    _flow_nav = std::make_unique<droj::core::nav::FlowFieldNav>(
        width, height, cell_size, droj::core::nav::Vec2f{origin.x, origin.y});
}

void DrojNativeAiDirector::set_navigation_obstacle(int gx, int gy, bool blocked) {
    if (_flow_nav) {
        _flow_nav->set_cost(gx, gy, blocked ? 255u : 1u);
    }
}

void DrojNativeAiDirector::update_flow_target(godot::Vector3 player_world_pos) {
    if (_flow_nav) {
        _flow_nav->build_flow_to_world_target({player_world_pos.x, player_world_pos.z});
    }
}

godot::Vector2 DrojNativeAiDirector::sample_flow_direction(godot::Vector3 agent_world_pos) const {
    if (!_flow_nav) return godot::Vector2(0.0f, 0.0f);
    const auto dir = _flow_nav->sample_flow({agent_world_pos.x, agent_world_pos.z});
    return godot::Vector2(dir.x, dir.y);
}

void DrojNativeAiDirector::clear_agents() {
    _agents.clear();
}

void DrojNativeAiDirector::upsert_agent(int32_t id, godot::Vector3 pos, godot::Vector3 vel, float radius, float max_speed) {
    const auto uid = static_cast<std::uint32_t>(id);
    for (auto& ag : _agents) {
        if (ag.id == uid) {
            ag.position = {pos.x, pos.z};
            ag.velocity = {vel.x, vel.z};
            ag.radius = radius;
            ag.max_speed = max_speed;
            return;
        }
    }
    _agents.push_back(droj::core::nav::CrowdAgent{
        uid, {pos.x, pos.z}, {vel.x, vel.z}, radius, max_speed
    });
}

godot::Vector2 DrojNativeAiDirector::compute_steering_velocity(int32_t agent_id, godot::Vector2 preferred_dir) const {
    if (!_flow_nav) return godot::Vector2(0.0f, 0.0f);
    const auto uid = static_cast<std::uint32_t>(agent_id);
    for (const auto& ag : _agents) {
        if (ag.id == uid) {
            const auto out = _flow_nav->compute_avoidance_velocity(
                ag, {preferred_dir.x, preferred_dir.y}, _agents, 1.5f);
            return godot::Vector2(out.x, out.y);
        }
    }
    return preferred_dir;
}

void DrojNativeAiDirector::register_goap_action(
    int32_t action_id,
    godot::String name,
    float cost,
    int64_t pre_vals,
    int64_t pre_mask,
    int64_t eff_vals,
    int64_t eff_mask) {
    droj::core::ai::GoapAction act;
    act.action_id = static_cast<std::uint32_t>(action_id);
    act.name = name.utf8().get_data();
    act.cost = cost;
    act.preconditions = {static_cast<std::uint64_t>(pre_vals), static_cast<std::uint64_t>(pre_mask)};
    act.effects = {static_cast<std::uint64_t>(eff_vals), static_cast<std::uint64_t>(eff_mask)};
    _goap.register_action(std::move(act));
}

godot::Dictionary DrojNativeAiDirector::plan_goap(
    int64_t start_vals,
    int64_t start_mask,
    int64_t goal_vals,
    int64_t goal_mask) const {
    const droj::core::ai::WorldState start{static_cast<std::uint64_t>(start_vals), static_cast<std::uint64_t>(start_mask)};
    const droj::core::ai::WorldState goal{static_cast<std::uint64_t>(goal_vals), static_cast<std::uint64_t>(goal_mask)};
    const auto plan = _goap.plan(start, goal);

    godot::Dictionary out;
    out["success"] = plan.success;
    out["total_cost"] = plan.total_cost;
    godot::PackedInt32Array ids;
    ids.resize(static_cast<int64_t>(plan.action_ids.size()));
    for (std::size_t i = 0; i < plan.action_ids.size(); ++i) {
        ids.set(static_cast<int64_t>(i), static_cast<int32_t>(plan.action_ids[i]));
    }
    out["action_ids"] = ids;
    return out;
}

godot::String DrojNativeAiDirector::evaluate_squad_tactic(
    float health_ratio,
    float distance_to_player,
    float frost_level,
    int nearby_allies) const {
    const auto dec = _utility.select_best({
        health_ratio, distance_to_player,
        health_ratio, frost_level,
        static_cast<float>(nearby_allies)
    });
    return godot::String(dec.action_name.c_str());
}

void DrojNativeAiDirector::_bind_methods() {
    using namespace godot;
    ClassDB::bind_method(D_METHOD("configure_flow_field", "width", "height", "cell_size", "origin"), &DrojNativeAiDirector::configure_flow_field);
    ClassDB::bind_method(D_METHOD("set_navigation_obstacle", "gx", "gy", "blocked"), &DrojNativeAiDirector::set_navigation_obstacle);
    ClassDB::bind_method(D_METHOD("update_flow_target", "player_world_pos"), &DrojNativeAiDirector::update_flow_target);
    ClassDB::bind_method(D_METHOD("sample_flow_direction", "agent_world_pos"), &DrojNativeAiDirector::sample_flow_direction);
    ClassDB::bind_method(D_METHOD("clear_agents"), &DrojNativeAiDirector::clear_agents);
    ClassDB::bind_method(D_METHOD("upsert_agent", "id", "pos", "vel", "radius", "max_speed"), &DrojNativeAiDirector::upsert_agent);
    ClassDB::bind_method(D_METHOD("compute_steering_velocity", "agent_id", "preferred_dir"), &DrojNativeAiDirector::compute_steering_velocity);
    ClassDB::bind_method(D_METHOD("register_goap_action", "action_id", "name", "cost", "pre_vals", "pre_mask", "eff_vals", "eff_mask"), &DrojNativeAiDirector::register_goap_action);
    ClassDB::bind_method(D_METHOD("plan_goap", "start_vals", "start_mask", "goal_vals", "goal_mask"), &DrojNativeAiDirector::plan_goap);
    ClassDB::bind_method(D_METHOD("evaluate_squad_tactic", "health_ratio", "distance_to_player", "frost_level", "nearby_allies"), &DrojNativeAiDirector::evaluate_squad_tactic);
}

} // namespace droj::native
