#pragma once

#include <cstdint>
#include <string>
#include <unordered_map>
#include <vector>

namespace droj::core::narrative {

enum class QuestNodeState : std::uint8_t {
    Locked = 0,
    Available = 1,
    Active = 2,
    Completed = 3,
    Failed = 4,
};

struct QuestObjective {
    std::uint32_t objective_id{0};
    std::string description;
    std::uint32_t target_count{1};
    std::uint32_t current_count{0};

    [[nodiscard]] bool is_done() const noexcept { return current_count >= target_count; }
};

struct QuestTransition {
    std::uint32_t target_stage_id{0};
    std::uint64_t required_flag_mask{0};
    std::uint64_t required_flag_values{0};
};

struct QuestStage {
    std::uint32_t stage_id{0};
    std::string title;
    bool is_terminal_success{false};
    bool is_terminal_failure{false};
    std::vector<QuestObjective> objectives;
    std::vector<QuestTransition> transitions;
};

/// Графовый конечный автомат квестов и ветвящихся диалогов с битовыми предикатами.
class QuestFsmGraph {
public:
    void clear();
    void add_stage(QuestStage stage);
    bool start_quest(std::uint32_t entry_stage_id);

    void set_world_flag(std::uint8_t bit, bool value) noexcept;
    [[nodiscard]] bool get_world_flag(std::uint8_t bit) const noexcept;

    bool advance_objective(std::uint32_t objective_id, std::uint32_t delta = 1u);
    bool try_transition();

    [[nodiscard]] QuestNodeState status() const noexcept { return _status; }
    [[nodiscard]] std::uint32_t current_stage_id() const noexcept { return _current_stage_id; }
    [[nodiscard]] std::uint64_t world_flags() const noexcept { return _world_flags; }

private:
    std::unordered_map<std::uint32_t, QuestStage> _stages;
    std::uint32_t _current_stage_id{0};
    QuestNodeState _status{QuestNodeState::Locked};
    std::uint64_t _world_flags{0};
};

} // namespace droj::core::narrative
