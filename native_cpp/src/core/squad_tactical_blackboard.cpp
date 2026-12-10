#include "droj/core/squad_tactical_blackboard.hpp"

#include <algorithm>
#include <cmath>
#include <limits>

namespace droj::core::ai {

namespace {
constexpr float TWO_PI_F = 6.28318530718f;
} // namespace

SquadTacticalCoordinator::SquadTacticalCoordinator(
    std::uint32_t melee_slots,
    std::uint32_t ranged_slots,
    std::uint32_t max_attack_tokens)
    : _max_attack_tokens(std::max(1u, max_attack_tokens)) {
    const std::uint32_t m_count = std::max(2u, melee_slots);
    const std::uint32_t r_count = std::max(2u, ranged_slots);
    _slots.reserve(m_count + r_count);

    for (std::uint32_t i = 0; i < m_count; ++i) {
        _slots.push_back(TacticalSlot{
            i,
            (static_cast<float>(i) / static_cast<float>(m_count)) * TWO_PI_F,
            2.45f,
            0u,
            false
        });
    }
    for (std::uint32_t j = 0; j < r_count; ++j) {
        _slots.push_back(TacticalSlot{
            m_count + j,
            (static_cast<float>(j) / static_cast<float>(r_count)) * TWO_PI_F + 0.25f,
            7.8f,
            0u,
            true
        });
    }
}

void SquadTacticalCoordinator::reset() {
    for (auto& s : _slots) {
        s.occupant_id = 0u;
    }
    _active_tokens.clear();
    _threat_tables.clear();
}

void SquadTacticalCoordinator::set_player_position(float px, float pz) noexcept {
    _player_x = px;
    _player_z = pz;
}

std::int32_t SquadTacticalCoordinator::acquire_slot(
    std::uint32_t enemy_id,
    TacticalRole role,
    float enemy_x,
    float enemy_z) {
    if (enemy_id == 0u) return -1;

    // Если слот уже закреплён за этим врагом — возвращаем его
    for (const auto& s : _slots) {
        if (s.occupant_id == enemy_id) {
            return static_cast<std::int32_t>(s.slot_index);
        }
    }

    const bool want_ranged = (role == TacticalRole::RangedArcher);
    int best_idx = -1;
    float best_dist_sq = std::numeric_limits<float>::max();

    for (std::size_t i = 0; i < _slots.size(); ++i) {
        const auto& s = _slots[i];
        if (s.occupant_id != 0u || s.is_ranged_ring != want_ranged) continue;

        const float sx = _player_x + std::cos(s.angle_rad) * s.ring_radius;
        const float sz = _player_z + std::sin(s.angle_rad) * s.ring_radius;
        const float dx = sx - enemy_x;
        const float dz = sz - enemy_z;
        const float d_sq = dx * dx + dz * dz;
        if (d_sq < best_dist_sq) {
            best_dist_sq = d_sq;
            best_idx = static_cast<int>(i);
        }
    }

    if (best_idx >= 0) {
        _slots[static_cast<std::size_t>(best_idx)].occupant_id = enemy_id;
        return static_cast<std::int32_t>(_slots[static_cast<std::size_t>(best_idx)].slot_index);
    }
    return -1;
}

void SquadTacticalCoordinator::release_slot(std::uint32_t enemy_id) {
    for (auto& s : _slots) {
        if (s.occupant_id == enemy_id) {
            s.occupant_id = 0u;
        }
    }
}

bool SquadTacticalCoordinator::get_slot_world_position(std::uint32_t enemy_id, float& out_x, float& out_z) const noexcept {
    for (const auto& s : _slots) {
        if (s.occupant_id == enemy_id) {
            out_x = _player_x + std::cos(s.angle_rad) * s.ring_radius;
            out_z = _player_z + std::sin(s.angle_rad) * s.ring_radius;
            return true;
        }
    }
    return false;
}

bool SquadTacticalCoordinator::try_acquire_attack_token(std::uint32_t enemy_id, float duration_sec) {
    if (enemy_id == 0u) return false;
    for (auto& tok : _active_tokens) {
        if (tok.enemy_id == enemy_id) {
            tok.remaining_sec = std::max(tok.remaining_sec, duration_sec);
            return true;
        }
    }
    if (_active_tokens.size() >= _max_attack_tokens) {
        return false;
    }
    _active_tokens.push_back(ActiveToken{enemy_id, std::max(0.1f, duration_sec)});
    return true;
}

void SquadTacticalCoordinator::release_attack_token(std::uint32_t enemy_id) {
    _active_tokens.erase(
        std::remove_if(_active_tokens.begin(), _active_tokens.end(),
            [enemy_id](const ActiveToken& t) { return t.enemy_id == enemy_id; }),
        _active_tokens.end()
    );
}

void SquadTacticalCoordinator::step_tokens(float dt_sec) {
    const float dt = std::max(0.0f, dt_sec);
    for (auto& tok : _active_tokens) {
        tok.remaining_sec -= dt;
    }
    _active_tokens.erase(
        std::remove_if(_active_tokens.begin(), _active_tokens.end(),
            [](const ActiveToken& t) { return t.remaining_sec <= 0.0f; }),
        _active_tokens.end()
    );
}

void SquadTacticalCoordinator::add_threat(
    std::uint32_t enemy_id,
    std::uint32_t target_id,
    float amount,
    float current_time_sec) {
    auto& list = _threat_tables[enemy_id];
    for (auto& entry : list) {
        if (entry.target_id == target_id) {
            entry.threat_score = std::max(0.0f, entry.threat_score + amount);
            entry.last_hit_time_sec = current_time_sec;
            return;
        }
    }
    list.push_back(ThreatEntry{target_id, std::max(0.0f, amount), current_time_sec});
}

void SquadTacticalCoordinator::decay_threats(float dt_sec, float decay_per_sec) {
    const float drop = std::max(0.0f, dt_sec * decay_per_sec);
    for (auto& [_, list] : _threat_tables) {
        for (auto& entry : list) {
            entry.threat_score = std::max(0.0f, entry.threat_score - drop);
        }
        list.erase(
            std::remove_if(list.begin(), list.end(),
                [](const ThreatEntry& e) { return e.threat_score <= 0.001f; }),
            list.end()
        );
    }
}

std::uint32_t SquadTacticalCoordinator::get_highest_threat_target(std::uint32_t enemy_id) const noexcept {
    auto it = _threat_tables.find(enemy_id);
    if (it == _threat_tables.end() || it->second.empty()) return 0u;

    std::uint32_t best_id = 0u;
    float best_score = -1.0f;
    for (const auto& entry : it->second) {
        if (entry.threat_score > best_score) {
            best_score = entry.threat_score;
            best_id = entry.target_id;
        }
    }
    return best_id;
}

} // namespace droj::core::ai
