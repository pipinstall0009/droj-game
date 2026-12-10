#include "droj/core/audio_dsp_engine.hpp"
#include "droj/core/loot_and_economy_graph.hpp"
#include "droj/core/quest_fsm_and_dialogue.hpp"
#include "droj/core/verlet_rope_and_cloth_sim.hpp"
#include "droj/core/squad_tactical_blackboard.hpp"

#include <cassert>
#include <cmath>
#include <iostream>
#include <vector>

namespace droj::tests {

void run_extended_cpp_tests() {
    // 1. Тест аудио DSP-движка (ветер, костёр, удар, реверберация)
    {
        droj::core::audio::WinterAudioDspEngine dsp(44100.0f);
        dsp.set_environment(0.75f, 0.6f, 0.35f);
        dsp.trigger_impact_transient(1.1f, 95.0f);

        std::vector<float> left(512, 0.0f);
        std::vector<float> right(512, 0.0f);
        dsp.synthesize_stereo_block(left.data(), right.data(), 512);

        assert(dsp.last_peak_amplitude() > 0.01f);
        assert(dsp.last_peak_amplitude() <= 1.0f);
    }

    // 2. Тест O(1) Vose Alias лута с pity-таймером и графа крафта
    {
        droj::core::economy::VoseAliasLootSampler sampler;
        sampler.build({
            {10u, 80.0f, 0u},
            {20u, 18.0f, 1u},
            {30u, 2.0f, 3u},
        });
        assert(sampler.entry_count() == 3u);

        std::uint32_t pity = 12u;
        const auto guaranteed = sampler.sample(999u, pity, 12u);
        assert(guaranteed.rarity >= 2u && pity == 0u);

        droj::core::economy::CraftingDependencyGraph graph;
        graph.add_recipe({1u, "iron_ore", {}, 5.0f});
        graph.add_recipe({2u, "frost_ingot", {1u}, 18.0f});
        graph.add_recipe({3u, "runic_axe", {2u}, 75.0f});

        std::vector<std::uint32_t> order;
        assert(graph.topological_sort(order));
        assert(order.size() == 3u);
        assert(order[0] == 1u && order[1] == 2u && order[2] == 3u);
    }

    // 3. Тест графового конечного автомата квестов
    {
        droj::core::narrative::QuestFsmGraph quest;
        droj::core::narrative::QuestStage stage1;
        stage1.stage_id = 1u;
        stage1.title = "Light the Beacon";
        stage1.objectives.push_back({100u, "Gather frostwood", 3u, 0u});
        stage1.transitions.push_back({2u, 0u, 0u});

        droj::core::narrative::QuestStage stage2;
        stage2.stage_id = 2u;
        stage2.title = "Quest Complete";
        stage2.is_terminal_success = true;

        quest.add_stage(stage1);
        quest.add_stage(stage2);
        assert(quest.start_quest(1u));
        assert(quest.status() == droj::core::narrative::QuestNodeState::Active);

        quest.advance_objective(100u, 2u);
        assert(quest.current_stage_id() == 1u);
        quest.advance_objective(100u, 1u);
        assert(quest.current_stage_id() == 2u);
        assert(quest.status() == droj::core::narrative::QuestNodeState::Completed);
    }

    // 4. Тест C++20 солвера ткани Верле с коллизией сферы
    {
        droj::core::physics::VerletClothSim cloth;
        cloth.build_grid(6, 7, 0.2f, 0.2f, 0.7f, 1.1f);
        cloth.set_sphere_collider({{0.0f, -0.55f, 0.05f}, 0.35f});
        assert(cloth.vertex_count() == 42u);
        assert(cloth.constraint_count() > 80u);

        for (int step = 0; step < 20; ++step) {
            cloth.step(0.016f, {0.4f, 0.0f, 1.6f}, -9.8f, 5);
        }

        const auto& pts = cloth.positions();
        for (const auto& p : pts) {
            assert(std::isfinite(p.x) && std::isfinite(p.y) && std::isfinite(p.z));
        }
    }

    // 5. Тест тактического координатора отряда (слоты окружения, токены атаки, угроза)
    {
        droj::core::ai::SquadTacticalCoordinator squad(6u, 4u, 2u);
        squad.set_player_position(10.0f, 10.0f);

        const auto s1 = squad.acquire_slot(101u, droj::core::ai::TacticalRole::MeleeVanguard, 12.0f, 10.0f);
        const auto s2 = squad.acquire_slot(102u, droj::core::ai::TacticalRole::Flanker, 8.0f, 10.0f);
        assert(s1 >= 0 && s2 >= 0 && s1 != s2);

        float sx = 0.0f, sz = 0.0f;
        assert(squad.get_slot_world_position(101u, sx, sz));

        assert(squad.try_acquire_attack_token(101u, 1.0f));
        assert(squad.try_acquire_attack_token(102u, 1.0f));
        assert(!squad.try_acquire_attack_token(103u, 1.0f)); // Лимит 2 токена
        squad.step_tokens(1.2f);
        assert(squad.active_attack_tokens() == 0u);
        assert(squad.try_acquire_attack_token(103u, 1.0f));

        squad.add_threat(101u, 1u, 50.0f, 1.0f);
        squad.add_threat(101u, 2u, 85.0f, 1.5f);
        assert(squad.get_highest_threat_target(101u) == 2u);
    }

    std::cout << "ALL 5 EXTENDED C++20 SYSTEM SUITES PASSED!" << std::endl;
}

} // namespace droj::tests
