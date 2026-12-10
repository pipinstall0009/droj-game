#include "droj/core/procedural_combat_ik.hpp"

#include <algorithm>
#include <cmath>

namespace droj::core::animation {

namespace {
inline Vec3a add_v(const Vec3a& a, const Vec3a& b) noexcept {
    return {a.x + b.x, a.y + b.y, a.z + b.z};
}
inline Vec3a sub_v(const Vec3a& a, const Vec3a& b) noexcept {
    return {a.x - b.x, a.y - b.y, a.z - b.z};
}
inline Vec3a mul_v(const Vec3a& a, float s) noexcept {
    return {a.x * s, a.y * s, a.z * s};
}
inline float dot_v(const Vec3a& a, const Vec3a& b) noexcept {
    return a.x * b.x + a.y * b.y + a.z * b.z;
}
inline float len_v(const Vec3a& a) noexcept {
    return std::sqrt(dot_v(a, a));
}
inline Vec3a norm_v(const Vec3a& a) noexcept {
    const float l = len_v(a);
    return (l > 1e-6f) ? mul_v(a, 1.0f / l) : Vec3a{0.0f, 1.0f, 0.0f};
}
inline Vec3a cross_v(const Vec3a& a, const Vec3a& b) noexcept {
    return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x};
}
} // namespace

TwoBoneIkOutput ProceduralCombatIkSolver::solve_two_bone_analytic(
    const Vec3a& root,
    const Vec3a& target,
    const Vec3a& pole_target,
    float upper_len,
    float lower_len) noexcept {
    TwoBoneIkOutput out;
    const float l1 = std::max(0.05f, upper_len);
    const float l2 = std::max(0.05f, lower_len);
    const Vec3a to_target = sub_v(target, root);
    const float raw_dist = len_v(to_target);
    const float max_reach = (l1 + l2) * 0.995f;
    const float min_reach = std::abs(l1 - l2) + 0.02f;
    const float dist = std::clamp(raw_dist, min_reach, max_reach);

    out.reached = raw_dist <= max_reach;
    const Vec3a dir = norm_v(to_target);
    out.end_effector = add_v(root, mul_v(dir, dist));

    // Law of cosines for upper-bone angle relative to root->target axis
    const float cos_angle = std::clamp(
        (l1 * l1 + dist * dist - l2 * l2) / (2.0f * l1 * dist), -1.0f, 1.0f);
    const float sin_angle = std::sqrt(std::max(0.0f, 1.0f - cos_angle * cos_angle));

    // Pole plane perpendicular to dir
    const Vec3a to_pole = sub_v(pole_target, root);
    Vec3a ortho_pole = sub_v(to_pole, mul_v(dir, dot_v(to_pole, dir)));
    if (len_v(ortho_pole) < 1e-5f) {
        ortho_pole = cross_v(dir, {1.0f, 0.0f, 0.0f});
        if (len_v(ortho_pole) < 1e-5f) {
            ortho_pole = cross_v(dir, {0.0f, 0.0f, 1.0f});
        }
    }
    const Vec3a bend_axis = norm_v(ortho_pole);

    out.mid_joint = add_v(
        root,
        add_v(mul_v(dir, l1 * cos_angle), mul_v(bend_axis, l1 * sin_angle)));
    return out;
}

void ProceduralCombatIkSolver::solve_fabrik_chain(
    std::vector<Vec3a>& io_joints,
    const Vec3a& target,
    std::uint32_t iterations,
    float tolerance) noexcept {
    if (io_joints.size() < 2u) {
        return;
    }

    const std::size_t n = io_joints.size();
    std::vector<float> lengths(n - 1u, 0.0f);
    for (std::size_t i = 0; i < n - 1u; ++i) {
        lengths[i] = std::max(0.01f, len_v(sub_v(io_joints[i + 1u], io_joints[i])));
    }

    const Vec3a origin = io_joints[0];
    for (std::uint32_t iter = 0; iter < iterations; ++iter) {
        if (len_v(sub_v(io_joints.back(), target)) <= tolerance) {
            break;
        }
        // Forward pass: pull end effector to target
        io_joints.back() = target;
        for (std::size_t i = n - 1u; i-- > 0u;) {
            const Vec3a dir = norm_v(sub_v(io_joints[i], io_joints[i + 1u]));
            io_joints[i] = add_v(io_joints[i + 1u], mul_v(dir, lengths[i]));
        }
        // Backward pass: pin root back to origin
        io_joints[0] = origin;
        for (std::size_t i = 0; i < n - 1u; ++i) {
            const Vec3a dir = norm_v(sub_v(io_joints[i + 1u], io_joints[i]));
            io_joints[i + 1u] = add_v(io_joints[i], mul_v(dir, lengths[i]));
        }
    }
}

void ProceduralCombatIkSolver::add_hit_recoil_impulse(const Vec3a& impulse) noexcept {
    recoil_vel_.x += impulse.x;
    recoil_vel_.y += impulse.y;
    recoil_vel_.z += impulse.z;
}

void ProceduralCombatIkSolver::step_recoil_spring(float dt) noexcept {
    const float clamped_dt = std::clamp(dt, 0.0f, 0.05f);
    constexpr float kStiffness = 180.0f;
    constexpr float kDamping = 16.0f;

    recoil_vel_.x += (-kStiffness * recoil_pos_.x - kDamping * recoil_vel_.x) * clamped_dt;
    recoil_vel_.y += (-kStiffness * recoil_pos_.y - kDamping * recoil_vel_.y) * clamped_dt;
    recoil_vel_.z += (-kStiffness * recoil_pos_.z - kDamping * recoil_vel_.z) * clamped_dt;

    recoil_pos_.x += recoil_vel_.x * clamped_dt;
    recoil_pos_.y += recoil_vel_.y * clamped_dt;
    recoil_pos_.z += recoil_vel_.z * clamped_dt;
}

} // namespace droj::core::animation
