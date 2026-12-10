#include "droj/core/ecs_registry.hpp"
#include "droj/core/job_system.hpp"
#include "droj/core/memory_arenas.hpp"
#include "droj/core/goap_utility_ai.hpp"
#include "droj/core/flow_field_nav.hpp"
#include "droj/core/spatial_bvh.hpp"
#include "droj/core/thermal_simulation.hpp"
#include "droj/core/combat_frame_engine.hpp"
#include "droj/core/terrain_erosion.hpp"
#include "droj/core/telemetry_replay.hpp"

#include <atomic>
#include <cassert>
#include <cmath>
#include <iostream>
#include <vector>

namespace {

struct TransformComp {
    float x{0.0f}, y{0.0f}, z{0.0f};
};

struct HealthComp {
    float hp{100.0f};
    float max_hp{100.0f};
};

void test_ecs_generational_sparse_set() {
    droj::core::ecs::Registry reg;
    const auto e1 = reg.create();
    const auto e2 = reg.create();
    assert(reg.is_alive(e1) && reg.is_alive(e2));
    assert(reg.alive_count() == 2u);

    reg.add<TransformComp>(e1, 1.0f, 2.0f, 3.0f);
    reg.add<HealthComp>(e1, 80.0f, 100.0f);
    reg.add<TransformComp>(e2, 4.0f, 5.0f, 6.0f);

    int visited = 0;
    reg.view<TransformComp, HealthComp>([&](droj::core::ecs::EntityId id, TransformComp& tr, HealthComp& hp) {
        assert(id == e1);
        tr.x += 10.0f;
        hp.hp -= 15.0f;
        ++visited;
    });
    assert(visited == 1);
    assert(std::abs(reg.get<TransformComp>(e1)->x - 11.0f) < 1e-4f);
    assert(std::abs(reg.get<HealthComp>(e1)->hp - 65.0f) < 1e-4f);

    reg.destroy(e1);
    assert(!reg.is_alive(e1));
    assert(reg.get<HealthComp>(e1) == nullptr);

    const auto e3 = reg.create();
    assert(e3.index() == e1.index());
    assert(e3.generation() != e1.generation());
    assert(!reg.is_alive(e1));
    assert(reg.is_alive(e3));
}

void test_job_system_parallel_for() {
    droj::core::jobs::JobSystem jobs(4);
    constexpr std::size_t N = 4096;
    std::vector<int> values(N, 0);

    jobs.parallel_for(0, N, 128, [&values](std::size_t idx) {
        values[idx] = static_cast<int>(idx * 2u + 1u);
    });

    for (std::size_t i = 0; i < N; ++i) {
        assert(values[i] == static_cast<int>(i * 2u + 1u));
    }
    assert(jobs.completed_jobs() >= 8u);
}

void test_memory_arenas_and_pool() {
    droj::core::memory::FrameArena arena(4096);
    {
        droj::core::memory::ScopedArenaMarker scope(arena);
        auto* p1 = arena.construct<TransformComp>(7.0f, 8.0f, 9.0f);
        assert(p1 != nullptr && std::abs(p1->y - 8.0f) < 1e-4f);
        assert(arena.used_bytes() >= sizeof(TransformComp));
    }
    assert(arena.used_bytes() == 0u);
    assert(arena.high_water_mark() >= sizeof(TransformComp));

    droj::core::memory::FixedBlockPool<HealthComp> pool(8);
    auto* h1 = pool.acquire(50.0f, 100.0f);
    auto* h2 = pool.acquire(75.0f, 100.0f);
    assert(h1 != nullptr && h2 != nullptr);
    assert(pool.active_count() == 2u);
    pool.release(h1);
    assert(pool.active_count() == 1u);
    pool.release(h2);
    assert(pool.active_count() == 0u);
}

void test_goap_and_utility_ai() {
    using namespace droj::core::ai;
    GoapPlanner planner;

    constexpr std::uint8_t HAS_AXE = 0;
    constexpr std::uint8_t NEAR_PLAYER = 1;
    constexpr std::uint8_t PLAYER_HIT = 2;

    GoapAction draw_axe;
    draw_axe.action_id = 1;
    draw_axe.name = "draw_axe";
    draw_axe.cost = 1.0f;
    draw_axe.effects.set(HAS_AXE, true);
    planner.register_action(draw_axe);

    GoapAction approach;
    approach.action_id = 2;
    approach.name = "approach_player";
    approach.cost = 2.0f;
    approach.preconditions.set(HAS_AXE, true);
    approach.effects.set(NEAR_PLAYER, true);
    planner.register_action(approach);

    GoapAction strike;
    strike.action_id = 3;
    strike.name = "frost_strike";
    strike.cost = 1.5f;
    strike.preconditions.set(HAS_AXE, true);
    strike.preconditions.set(NEAR_PLAYER, true);
    strike.effects.set(PLAYER_HIT, true);
    planner.register_action(strike);

    WorldState start;
    start.set(HAS_AXE, false);
    start.set(NEAR_PLAYER, false);
    start.set(PLAYER_HIT, false);

    WorldState goal;
    goal.set(PLAYER_HIT, true);

    const auto plan = planner.plan(start, goal);
    assert(plan.success);
    assert(plan.action_ids.size() == 3u);
    assert(plan.action_ids[0] == 1u && plan.action_ids[1] == 2u && plan.action_ids[2] == 3u);

    UtilityEvaluator util;
    util.add_action({"attack", 10u, 1.0f, {{"hp", CurveType::Linear, 0.0f, 1.0f, 1.0f, 1.0f, 0.5f}}});
    util.add_action({"flee", 20u, 1.2f, {{"hp", CurveType::Inverse, 0.0f, 1.0f, 1.0f, 2.0f, 0.5f}}});
    const auto low_hp_decision = util.select_best({0.1f, 0.1f});
    assert(low_hp_decision.action_id == 20u);
}

void test_flow_field_and_avoidance() {
    droj::core::nav::FlowFieldNav nav(16, 16, 2.0f, {0.0f, 0.0f});
    nav.set_cost(5, 5, 255u);
    nav.build_flow_to_world_target({20.0f, 20.0f});

    const auto flow = nav.sample_flow({2.0f, 2.0f});
    assert(flow.length() > 0.5f);
    assert(flow.x > 0.0f && flow.y > 0.0f);

    droj::core::nav::CrowdAgent self{1u, {4.0f, 4.0f}, {0.0f, 0.0f}, 0.6f, 4.5f};
    std::vector<droj::core::nav::CrowdAgent> neighbors = {
        self,
        {2u, {4.7f, 4.0f}, {-1.0f, 0.0f}, 0.6f, 4.5f}
    };
    const auto steer = nav.compute_avoidance_velocity(self, {1.0f, 0.0f}, neighbors, 1.5f);
    assert(steer.length() <= self.max_speed + 1e-3f);
}

void test_spatial_bvh_and_hash() {
    droj::core::spatial::DynamicBvh bvh;
    const int n1 = bvh.insert(101u, {{0.0f, 0.0f, 0.0f}, {1.0f, 1.0f, 1.0f}});
    const int n2 = bvh.insert(202u, {{10.0f, 0.0f, 10.0f}, {11.0f, 1.0f, 11.0f}});
    assert(bvh.active_leaf_count() == 2u);

    std::vector<std::uint32_t> hits;
    bvh.query_sphere({0.5f, 0.5f, 0.5f}, 1.5f, hits);
    assert(hits.size() == 1u && hits[0] == 101u);

    bvh.update(n2, {{0.8f, 0.0f, 0.8f}, {1.8f, 1.0f, 1.8f}});
    bvh.query_sphere({0.8f, 0.5f, 0.8f}, 1.5f, hits);
    assert(hits.size() == 2u);
    bvh.remove(n1);
    assert(bvh.active_leaf_count() == 1u);

    droj::core::spatial::SpatialHashGrid grid(4.0f);
    grid.insert(1u, {1.0f, 0.0f, 1.0f});
    grid.insert(2u, {20.0f, 0.0f, 20.0f});
    grid.query_radius({1.2f, 0.0f, 1.2f}, 2.0f, hits);
    assert(hits.size() == 1u && hits[0] == 1u);
}

void test_thermal_and_combat_and_terrain_and_telemetry() {
    droj::core::survival::ThermalSimulationGrid thermal(16, 16, 2.0f, -16.0f, -16.0f);
    thermal.set_ambient_conditions(-18.0f, 2.0f, 0.0f, 0.5f);
    thermal.upsert_heat_source({1u, 0.0f, 0.0f, 6.0f, 35.0f, 1.0f, true});
    thermal.step(0.5f, 2);

    const auto warm = thermal.sample_at(0.0f, 0.0f);
    const auto cold = thermal.sample_at(-14.0f, -14.0f);
    assert(warm.temperature_c > cold.temperature_c);

    droj::core::combat::CombatFrameEngine combat;
    combat.queue_input(droj::core::combat::CombatActionType::Parry, 0.25f);
    combat.step(0.02f);
    assert(combat.is_parry_active());
    const auto parry_hit = combat.resolve_incoming_hit(40.0f, 30.0f, 0.2f, 99u);
    assert(parry_hit.parried && !parry_hit.landed);

    combat.reset();
    combat.queue_input(droj::core::combat::CombatActionType::Attack, 0.2f);
    combat.step(0.02f);
    assert(combat.combo_step() == 1u);
    const auto stagger_hit = combat.resolve_incoming_hit(30.0f, 120.0f, 0.5f, 123u);
    assert(stagger_hit.landed && stagger_hit.triggered_stagger);

    droj::core::world::TerrainErosionGenerator terrain(32, 32, 777u);
    terrain.generate_fbm_heightmap(0.06f, 4, 6.0f);
    terrain.apply_hydraulic_erosion({400u, 24, 0.1f, 4.0f, 0.3f, 0.3f, 0.02f, 4.0f});
    const auto poisson = droj::core::world::TerrainErosionGenerator::generate_poisson_disk(40.0f, 40.0f, 3.5f, 42u);
    assert(poisson.size() >= 20u);

    droj::core::telemetry::TelemetryAndReplayRecorder rec(32u);
    for (int i = 0; i < 40; ++i) {
        rec.push_frame_sample({static_cast<std::uint64_t>(i), 1.5f + 0.05f * static_cast<float>(i % 10), 0.4f, 0.5f, 0.3f});
        rec.record_input({static_cast<std::uint32_t>(i), 1.0f, 0.0f, 0.0f, -1.0f, 0x03});
    }
    const auto pct = rec.compute_percentiles();
    assert(pct.sample_count == 32u && pct.p95_ms >= pct.p50_ms);
    const auto bin = rec.serialize_replay_binary();
    droj::core::telemetry::TelemetryAndReplayRecorder rec2(32u);
    assert(rec2.deserialize_replay_binary(bin));
    assert(rec2.replay_frame_count() == 40u);
    assert(rec2.compute_replay_crc32() == rec.compute_replay_crc32());
}

} // namespace

namespace droj::tests { void run_extended_cpp_tests(); void run_av_cpp_tests(); void run_combat_anim_cpp_tests(); }

int main() {
    test_ecs_generational_sparse_set();
    test_job_system_parallel_for();
    test_memory_arenas_and_pool();
    test_goap_and_utility_ai();
    test_flow_field_and_avoidance();
    test_spatial_bvh_and_hash();
    test_thermal_and_combat_and_terrain_and_telemetry();
    droj::tests::run_extended_cpp_tests();
    droj::tests::run_av_cpp_tests();
    droj::tests::run_combat_anim_cpp_tests();
    std::cout << "ALL 19 C++20 CORE + AV SYSTEM SUITES PASSED!" << std::endl;
    return 0;
}
