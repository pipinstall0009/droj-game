#pragma once

#include <cstdint>

namespace droj::core::combat {

enum class DefenseOutcome : std::uint8_t {
    UnblockedHit = 0,
    GuardBlock = 1,
    PerfectDeflect = 2,
    GuardBroken = 3,
    HyperArmorTrade = 4
};

struct PostureConfig {
    float max_hp{100.0f};
    float max_posture{100.0f};
    float base_deflect_window_sec{0.18f};
    float min_deflect_window_sec{0.065f};
    float mash_penalty_decay_sec{0.55f};
    float posture_regen_per_sec{22.0f};
    float posture_regen_delay_sec{1.15f};
};

struct IncomingStrike {
    float hp_damage{25.0f};
    float posture_damage{30.0f};
    float poise_damage{35.0f};
    bool unblockable{false};
};

struct StrikeResolution {
    DefenseOutcome outcome{DefenseOutcome::UnblockedHit};
    float hp_damage_taken{0.0f};
    float defender_posture_delta{0.0f};
    float attacker_posture_damage{0.0f};
    bool riposte_opened{false};
    float hitstop_sec{0.0f};
};

class PostureAndDeflectFsm {
public:
    explicit PostureAndDeflectFsm(const PostureConfig& cfg = PostureConfig{});

    void press_guard_or_deflect() noexcept;
    void release_guard() noexcept;
    void set_hyper_armor(bool active, float poise_bonus = 40.0f) noexcept;
    void step(float dt) noexcept;

    [[nodiscard]] StrikeResolution resolve_incoming_strike(const IncomingStrike& strike) noexcept;

    [[nodiscard]] float current_hp() const noexcept { return hp_; }
    [[nodiscard]] float current_posture() const noexcept { return posture_; }
    [[nodiscard]] float posture_ratio() const noexcept { return posture_ / cfg_.max_posture; }
    [[nodiscard]] float active_deflect_window_sec() const noexcept;
    [[nodiscard]] bool is_guard_broken() const noexcept { return guard_break_timer_ > 0.0f; }
    [[nodiscard]] bool is_deflect_window_open() const noexcept { return deflect_timer_ > 0.0f; }

private:
    PostureConfig cfg_{};
    float hp_{100.0f};
    float posture_{0.0f};
    float time_since_hit_sec_{10.0f};
    bool holding_guard_{false};
    float deflect_timer_{0.0f};
    float mash_penalty_timer_{0.0f};
    std::uint32_t mash_count_{0u};
    float guard_break_timer_{0.0f};
    bool hyper_armor_active_{false};
    float current_poise_{50.0f};
};

} // namespace droj::core::combat
