#pragma once

#include <cstdint>
#include <unordered_map>
#include <vector>

namespace droj::core::ai {

enum class TacticalRole : std::uint8_t {
    MeleeVanguard = 0,
    Flanker = 1,
    RangedArcher = 2,
    BossWarden = 3,
};

struct TacticalSlot {
    std::uint32_t slot_index{0};
    float angle_rad{0.0f};
    float ring_radius{2.6f};
    std::uint32_t occupant_id{0}; // 0 = свободен
    bool is_ranged_ring{false};
};

struct ThreatEntry {
    std::uint32_t target_id{0};
    float threat_score{0.0f};
    float last_hit_time_sec{0.0f};
};

/// Тактический координатор отряда врагов на C++20:
/// распределение круговых слотов окружения, семафор токенов атаки (anti-dogpile) и таблица угрозы.
class SquadTacticalCoordinator {
public:
    SquadTacticalCoordinator(std::uint32_t melee_slots = 8u, std::uint32_t ranged_slots = 6u, std::uint32_t max_attack_tokens = 2u);

    void reset();
    void set_player_position(float px, float pz) noexcept;

    std::int32_t acquire_slot(std::uint32_t enemy_id, TacticalRole role, float enemy_x, float enemy_z);
    void release_slot(std::uint32_t enemy_id);
    [[nodiscard]] bool get_slot_world_position(std::uint32_t enemy_id, float& out_x, float& out_z) const noexcept;

    bool try_acquire_attack_token(std::uint32_t enemy_id, float duration_sec = 1.1f);
    void release_attack_token(std::uint32_t enemy_id);
    void step_tokens(float dt_sec);

    void add_threat(std::uint32_t enemy_id, std::uint32_t target_id, float amount, float current_time_sec);
    void decay_threats(float dt_sec, float decay_per_sec = 4.0f);
    [[nodiscard]] std::uint32_t get_highest_threat_target(std::uint32_t enemy_id) const noexcept;

    [[nodiscard]] std::uint32_t active_attack_tokens() const noexcept {
        return static_cast<std::uint32_t>(_active_tokens.size());
    }
    [[nodiscard]] std::uint32_t max_attack_tokens() const noexcept { return _max_attack_tokens; }

private:
    struct ActiveToken {
        std::uint32_t enemy_id{0};
        float remaining_sec{0.0f};
    };

    float _player_x{0.0f};
    float _player_z{0.0f};
    std::uint32_t _max_attack_tokens{2u};

    std::vector<TacticalSlot> _slots;
    std::vector<ActiveToken> _active_tokens;
    std::unordered_map<std::uint32_t, std::vector<ThreatEntry>> _threat_tables;
};

} // namespace droj::core::ai
