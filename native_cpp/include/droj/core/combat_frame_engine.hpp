#pragma once

#include <cstdint>
#include <vector>

namespace droj::core::combat {

enum class CombatActionType : std::uint8_t {
    None = 0,
    Interact = 1,
    Attack = 2,
    Parry = 3,
    Dash = 4,
};

enum class CombatPhase : std::uint8_t {
    Idle = 0,
    Startup = 1,
    Active = 2,
    Recovery = 3,
    ParryWindow = 4,
    DashIFrames = 5,
    Staggered = 6,
};

enum class StatusEffectType : std::uint8_t {
    Frostbite = 0,
    Burn = 1,
    Bleed = 2,
};

struct BufferedInput {
    CombatActionType action{CombatActionType::None};
    float ttl_sec{0.18f};
    std::uint8_t priority{0};
};

struct StatusInstance {
    StatusEffectType type{StatusEffectType::Frostbite};
    float remaining_sec{0.0f};
    float dps{0.0f};
    std::uint32_t stacks{1};
};

struct HitResolution {
    bool landed{false};
    bool parried{false};
    bool evaded_by_iframes{false};
    bool triggered_stagger{false};
    bool is_critical{false};
    float final_damage{0.0f};
    float poise_damage{0.0f};
};

/// Кадрово-точный боевой движок: буфер команд (DASH > PARRY > ATTACK > INTERACT),
/// 3-шаговое комбо, окна парирования и i-frames, баланс стойкости (Poise) и статусные эффекты.
class CombatFrameEngine {
public:
    void reset();
    void queue_input(CombatActionType action, float buffer_window_sec = 0.20f);
    void step(float dt_sec);

    [[nodiscard]] HitResolution resolve_incoming_hit(
        float raw_damage,
        float poise_damage,
        float crit_chance,
        std::uint64_t rng_roll_seed) noexcept;

    void apply_status(StatusEffectType type, float duration_sec, float dps);
    float consume_pending_status_damage() noexcept;

    [[nodiscard]] CombatPhase current_phase() const noexcept { return _phase; }
    [[nodiscard]] std::uint8_t combo_step() const noexcept { return _combo_step; }
    [[nodiscard]] float current_poise() const noexcept { return _poise; }
    [[nodiscard]] bool is_invulnerable() const noexcept { return _phase == CombatPhase::DashIFrames; }
    [[nodiscard]] bool is_parry_active() const noexcept { return _phase == CombatPhase::ParryWindow; }
    [[nodiscard]] float combo_damage_multiplier() const noexcept;
    [[nodiscard]] std::size_t active_status_count() const noexcept { return _statuses.size(); }

private:
    static std::uint8_t priority_of(CombatActionType action) noexcept;
    void try_consume_buffered_input();
    void start_action(CombatActionType action);

    CombatPhase _phase{CombatPhase::Idle};
    float _phase_timer{0.0f};
    std::uint8_t _combo_step{0};
    float _combo_reset_timer{0.0f};

    float _max_poise{100.0f};
    float _poise{100.0f};
    float _poise_regen_delay{0.0f};
    float _pending_status_dmg{0.0f};

    std::vector<BufferedInput> _input_buffer;
    std::vector<StatusInstance> _statuses;
};

} // namespace droj::core::combat
