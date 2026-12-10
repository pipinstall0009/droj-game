#include "droj/core/lockon_and_telegraph_ai.hpp"

#include <algorithm>
#include <cmath>

namespace droj::core::combat {

std::uint32_t LockOnAndTelegraphSystem::acquire_best_target(
    const std::vector<LockOnCandidate>& candidates,
    float cam_x, float cam_y, float cam_z,
    float cam_fwd_x, float cam_fwd_y, float cam_fwd_z,
    float max_range_m,
    float max_cone_deg) const noexcept {
    const float fwd_len = std::max(0.0001f, std::sqrt(cam_fwd_x * cam_fwd_x + cam_fwd_y * cam_fwd_y + cam_fwd_z * cam_fwd_z));
    const float fx = cam_fwd_x / fwd_len;
    const float fy = cam_fwd_y / fwd_len;
    const float fz = cam_fwd_z / fwd_len;
    const float min_dot = std::cos(std::clamp(max_cone_deg, 5.0f, 89.0f) * 3.14159265f / 180.0f);

    std::uint32_t best_id = 0u;
    float best_score = -1.0f;

    for (const auto& c : candidates) {
        if (!c.alive || !c.has_line_of_sight) {
            continue;
        }
        const float dx = c.x - cam_x;
        const float dy = c.y - cam_y;
        const float dz = c.z - cam_z;
        const float dist = std::sqrt(dx * dx + dy * dy + dz * dz);
        if (dist < 0.1f || dist > max_range_m) {
            continue;
        }
        const float dot = (dx * fx + dy * fy + dz * fz) / dist;
        if (dot < min_dot) {
            continue;
        }
        const float score = (dot * 2.2f) + (1.0f - dist / max_range_m);
        if (score > best_score) {
            best_score = score;
            best_id = c.entity_id;
        }
    }
    return best_id;
}

std::uint32_t LockOnAndTelegraphSystem::switch_target_lateral(
    const std::vector<LockOnCandidate>& candidates,
    std::uint32_t current_target_id,
    float cam_x, float cam_y, float cam_z,
    float cam_right_x, float cam_right_y, float cam_right_z,
    bool switch_right) const noexcept {
    std::uint32_t best_id = current_target_id;
    float best_score = -1e9f;

    for (const auto& c : candidates) {
        if (!c.alive || !c.has_line_of_sight || c.entity_id == current_target_id) {
            continue;
        }
        const float dx = c.x - cam_x;
        const float dy = c.y - cam_y;
        const float dz = c.z - cam_z;
        const float dist = std::max(0.1f, std::sqrt(dx * dx + dy * dy + dz * dz));
        const float lateral = (dx * cam_right_x + dy * cam_right_y + dz * cam_right_z) / dist;
        if (switch_right && lateral <= 0.05f) {
            continue;
        }
        if (!switch_right && lateral >= -0.05f) {
            continue;
        }
        const float score = std::abs(lateral) - dist * 0.03f;
        if (score > best_score) {
            best_score = score;
            best_id = c.entity_id;
        }
    }
    return best_id;
}

void LockOnAndTelegraphSystem::start_enemy_telegraph(
    float windup_sec, float parry_window_sec, bool will_feint) noexcept {
    windup_sec_ = std::max(0.1f, windup_sec);
    parry_window_sec_ = std::max(0.08f, parry_window_sec);
    will_feint_ = will_feint;
    timer_ = 0.0f;
    phase_ = TelegraphPhase::Windup;
}

void LockOnAndTelegraphSystem::step_telegraph(float dt) noexcept {
    if (phase_ == TelegraphPhase::None) {
        return;
    }
    timer_ += std::clamp(dt, 0.0f, 0.05f);

    if (phase_ == TelegraphPhase::Windup) {
        if (timer_ >= windup_sec_) {
            if (will_feint_) {
                phase_ = TelegraphPhase::FeintCancel;
                timer_ = 0.0f;
            } else {
                phase_ = TelegraphPhase::ParryWindow;
                timer_ = 0.0f;
            }
        }
    } else if (phase_ == TelegraphPhase::ParryWindow) {
        if (timer_ >= parry_window_sec_) {
            phase_ = TelegraphPhase::ActiveStrike;
            timer_ = 0.0f;
        }
    } else if (phase_ == TelegraphPhase::ActiveStrike || phase_ == TelegraphPhase::FeintCancel) {
        if (timer_ >= 0.14f) {
            phase_ = TelegraphPhase::Recovery;
            timer_ = 0.0f;
        }
    } else if (phase_ == TelegraphPhase::Recovery) {
        if (timer_ >= 0.25f) {
            phase_ = TelegraphPhase::None;
            timer_ = 0.0f;
        }
    }
}

} // namespace droj::core::combat
