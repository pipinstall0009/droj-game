#pragma once

#include <cstdint>
#include <vector>

namespace droj::core::combat {

struct LockOnCandidate {
    std::uint32_t entity_id{0u};
    float x{0.0f}, y{0.0f}, z{0.0f};
    bool has_line_of_sight{true};
    bool alive{true};
};

enum class TelegraphPhase : std::uint8_t {
    None = 0,
    Windup = 1,
    ParryWindow = 2,
    ActiveStrike = 3,
    FeintCancel = 4,
    Recovery = 5
};

class LockOnAndTelegraphSystem {
public:
    [[nodiscard]] std::uint32_t acquire_best_target(
        const std::vector<LockOnCandidate>& candidates,
        float cam_x, float cam_y, float cam_z,
        float cam_fwd_x, float cam_fwd_y, float cam_fwd_z,
        float max_range_m = 28.0f,
        float max_cone_deg = 48.0f) const noexcept;

    [[nodiscard]] std::uint32_t switch_target_lateral(
        const std::vector<LockOnCandidate>& candidates,
        std::uint32_t current_target_id,
        float cam_x, float cam_y, float cam_z,
        float cam_right_x, float cam_right_y, float cam_right_z,
        bool switch_right) const noexcept;

    void start_enemy_telegraph(float windup_sec, float parry_window_sec, bool will_feint) noexcept;
    void step_telegraph(float dt) noexcept;

    [[nodiscard]] TelegraphPhase telegraph_phase() const noexcept { return phase_; }
    [[nodiscard]] bool is_parryable_flash() const noexcept { return phase_ == TelegraphPhase::ParryWindow; }

private:
    TelegraphPhase phase_{TelegraphPhase::None};
    float timer_{0.0f};
    float windup_sec_{0.45f};
    float parry_window_sec_{0.18f};
    bool will_feint_{false};
};

} // namespace droj::core::combat
