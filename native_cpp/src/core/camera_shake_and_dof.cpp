#include "droj/core/camera_shake_and_dof.hpp"

#include <algorithm>
#include <cmath>

namespace droj::core::visual {

float CameraShakeAndDofSolver::pseudo_noise_1d(float x) noexcept {
    return std::sin(x * 1.0f) * 0.55f +
           std::sin(x * 2.37f + 1.3f) * 0.30f +
           std::sin(x * 5.13f + 2.7f) * 0.15f;
}

void CameraShakeAndDofSolver::add_trauma(float amount_01) noexcept {
    state_.trauma_01 = std::clamp(state_.trauma_01 + std::max(0.0f, amount_01), 0.0f, 1.0f);
}

void CameraShakeAndDofSolver::trigger_fov_kick(float delta_deg) noexcept {
    state_.fov_offset_deg = std::clamp(state_.fov_offset_deg + delta_deg, -12.0f, 16.0f);
}

void CameraShakeAndDofSolver::set_target_focus_distance(float dist_m) noexcept {
    target_focus_m_ = std::clamp(dist_m, 0.5f, 120.0f);
}

void CameraShakeAndDofSolver::reset() noexcept {
    state_ = CameraFxState{};
    elapsed_sec_ = 0.0f;
    fov_velocity_ = 0.0f;
    target_focus_m_ = 12.0f;
}

void CameraShakeAndDofSolver::step(float dt) noexcept {
    const float clamped_dt = std::clamp(dt, 0.0f, 0.05f);
    elapsed_sec_ += clamped_dt;

    // Trauma decays linearly; shake amplitude is trauma^2 for tactile punch
    state_.trauma_01 = std::max(0.0f, state_.trauma_01 - clamped_dt * 1.65f);
    const float shake = state_.trauma_01 * state_.trauma_01;

    const float t = elapsed_sec_ * 22.0f;
    state_.offset_x = pseudo_noise_1d(t + 11.0f) * 0.18f * shake;
    state_.offset_y = pseudo_noise_1d(t + 37.0f) * 0.16f * shake;
    state_.offset_z = pseudo_noise_1d(t + 71.0f) * 0.10f * shake;

    state_.rot_pitch_deg = pseudo_noise_1d(t + 103.0f) * 2.4f * shake;
    state_.rot_yaw_deg = pseudo_noise_1d(t + 149.0f) * 2.1f * shake;
    state_.rot_roll_deg = pseudo_noise_1d(t + 193.0f) * 3.2f * shake;

    // Underdamped spring returning FOV offset to 0
    constexpr float kStiffness = 140.0f;
    constexpr float kDamping = 18.0f;
    const float accel = -kStiffness * state_.fov_offset_deg - kDamping * fov_velocity_;
    fov_velocity_ += accel * clamped_dt;
    state_.fov_offset_deg += fov_velocity_ * clamped_dt;

    // Smooth focal rack
    const float alpha = std::clamp(clamped_dt * 7.5f, 0.0f, 1.0f);
    state_.focus_distance_m += (target_focus_m_ - state_.focus_distance_m) * alpha;
}

} // namespace droj::core::visual
