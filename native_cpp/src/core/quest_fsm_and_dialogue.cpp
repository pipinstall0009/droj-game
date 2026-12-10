#include "droj/core/quest_fsm_and_dialogue.hpp"

#include <algorithm>

namespace droj::core::narrative {

void QuestFsmGraph::clear() {
    _stages.clear();
    _current_stage_id = 0;
    _status = QuestNodeState::Locked;
    _world_flags = 0;
}

void QuestFsmGraph::add_stage(QuestStage stage) {
    const std::uint32_t id = stage.stage_id;
    _stages.emplace(id, std::move(stage));
}

bool QuestFsmGraph::start_quest(std::uint32_t entry_stage_id) {
    if (_stages.find(entry_stage_id) == _stages.end()) {
        return false;
    }
    _current_stage_id = entry_stage_id;
    _status = QuestNodeState::Active;
    return true;
}

void QuestFsmGraph::set_world_flag(std::uint8_t bit, bool value) noexcept {
    if (bit >= 64u) return;
    const std::uint64_t mask = std::uint64_t{1} << bit;
    if (value) _world_flags |= mask;
    else _world_flags &= ~mask;
}

bool QuestFsmGraph::get_world_flag(std::uint8_t bit) const noexcept {
    if (bit >= 64u) return false;
    return (_world_flags & (std::uint64_t{1} << bit)) != 0u;
}

bool QuestFsmGraph::advance_objective(std::uint32_t objective_id, std::uint32_t delta) {
    if (_status != QuestNodeState::Active) return false;
    auto it = _stages.find(_current_stage_id);
    if (it == _stages.end()) return false;

    bool updated = false;
    for (auto& obj : it->second.objectives) {
        if (obj.objective_id == objective_id) {
            obj.current_count = std::min(obj.target_count, obj.current_count + delta);
            updated = true;
        }
    }
    if (updated) {
        try_transition();
    }
    return updated;
}

bool QuestFsmGraph::try_transition() {
    if (_status != QuestNodeState::Active) return false;
    auto it = _stages.find(_current_stage_id);
    if (it == _stages.end()) return false;

    const QuestStage& stage = it->second;
    for (const auto& obj : stage.objectives) {
        if (!obj.is_done()) {
            return false;
        }
    }

    if (stage.is_terminal_success) {
        _status = QuestNodeState::Completed;
        return true;
    }
    if (stage.is_terminal_failure) {
        _status = QuestNodeState::Failed;
        return true;
    }

    for (const auto& tr : stage.transitions) {
        if (((_world_flags ^ tr.required_flag_values) & tr.required_flag_mask) == 0u) {
            auto next_it = _stages.find(tr.target_stage_id);
            if (next_it != _stages.end()) {
                _current_stage_id = tr.target_stage_id;
                if (next_it->second.is_terminal_success) _status = QuestNodeState::Completed;
                else if (next_it->second.is_terminal_failure) _status = QuestNodeState::Failed;
                return true;
            }
        }
    }

    return false;
}

} // namespace droj::core::narrative
