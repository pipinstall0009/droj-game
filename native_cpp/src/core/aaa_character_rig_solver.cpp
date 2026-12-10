#include "droj/core/aaa_character_rig_solver.hpp"
#include <algorithm>
#include <cmath>

namespace droj::core::rigging {

SwingTwistResult AaaCharacterRigSolver::decompose_swing_twist(
    const RigQuat& rotation,
    const RigVec3& twist_axis) noexcept {
  const RigVec3 axis = twist_axis.normalized_or({0.0f, 1.0f, 0.0f});
  const RigQuat q = rotation.normalized();
  const RigVec3 r{q.x, q.y, q.z};
  const float proj = r.dot(axis);
  const RigVec3 p = axis * proj;

  RigQuat twist{p.x, p.y, p.z, q.w};
  const float twist_len_sq = twist.x * twist.x + twist.y * twist.y +
                             twist.z * twist.z + twist.w * twist.w;
  if (twist_len_sq < 1e-8f) {
    twist = RigQuat{0.0f, 0.0f, 0.0f, 1.0f};
  } else {
    twist = twist.normalized();
  }

  if (twist.w < 0.0f) {
    twist.x = -twist.x;
    twist.y = -twist.y;
    twist.z = -twist.z;
    twist.w = -twist.w;
  }

  const RigQuat twist_conj{-twist.x, -twist.y, -twist.z, twist.w};
  const RigQuat swing = (q * twist_conj).normalized();

  const float sin_half = std::sqrt(
      std::clamp(twist.x * twist.x + twist.y * twist.y + twist.z * twist.z, 0.0f, 1.0f));
  float angle = 2.0f * std::atan2(sin_half, std::clamp(twist.w, -1.0f, 1.0f));
  if (RigVec3{twist.x, twist.y, twist.z}.dot(axis) < 0.0f) {
    angle = -angle;
  }

  return SwingTwistResult{swing, twist, angle};
}

std::array<RigQuat, 3> AaaCharacterRigSolver::compute_twist_dispersion(
    const RigQuat& distal_local_rot,
    const RigVec3& twist_axis,
    const TwistDispersionChain& chain) noexcept {
  const RigVec3 axis = twist_axis.normalized_or({0.0f, 1.0f, 0.0f});
  const SwingTwistResult st = decompose_swing_twist(distal_local_rot, axis);
  const float clamped_angle = std::clamp(st.twist_angle_rad,
                                         -chain.max_twist_rad,
                                         chain.max_twist_rad);

  std::array<RigQuat, 3> out{};
  float prev_weight = 0.0f;
  for (std::size_t i = 0; i < 3; ++i) {
    const float delta_weight = std::max(0.0f, chain.weights[i] - prev_weight);
    prev_weight = chain.weights[i];
    out[i] = RigQuat::from_axis_angle(axis, clamped_angle * delta_weight);
  }
  return out;
}

RigQuat AaaCharacterRigSolver::compute_clamped_ankle_tilt(
    const RigVec3& ground_normal,
    float max_pitch_rad,
    float max_roll_rad) noexcept {
  const RigVec3 n = ground_normal.normalized_or({0.0f, 1.0f, 0.0f});
  const float pitch = std::clamp(std::atan2(n.z, std::max(0.05f, n.y)),
                                 -max_pitch_rad, max_pitch_rad);
  const float roll = std::clamp(-std::atan2(n.x, std::max(0.05f, n.y)),
                                -max_roll_rad, max_roll_rad);
  const RigQuat q_pitch = RigQuat::from_axis_angle({1.0f, 0.0f, 0.0f}, pitch);
  const RigQuat q_roll = RigQuat::from_axis_angle({0.0f, 0.0f, 1.0f}, roll);
  return (q_pitch * q_roll).normalized();
}

FootLockOutput AaaCharacterRigSolver::solve_pelvis_and_foot_lock(
    const FootLockInput& input) noexcept {
  const float dt = std::clamp(input.dt, 0.0005f, 0.05f);
  const float alpha = 1.0f - std::exp(-18.0f * dt);

  const float delta_l = input.ground_height_left - input.animated_left_foot.y;
  const float delta_r = input.ground_height_right - input.animated_right_foot.y;
  const float raw_pelvis_drop = std::clamp(std::min(delta_l, delta_r),
                                           -input.max_pelvis_drop_m,
                                           0.12f);

  const float desired_l_y = input.left_in_stance_phase
                                ? input.ground_height_left
                                : input.animated_left_foot.y + raw_pelvis_drop;
  const float desired_r_y = input.right_in_stance_phase
                                ? input.ground_height_right
                                : input.animated_right_foot.y + raw_pelvis_drop;

  if (!initialized_) {
    smoothed_pelvis_y_ = raw_pelvis_drop;
    smoothed_left_y_ = desired_l_y;
    smoothed_right_y_ = desired_r_y;
    initialized_ = true;
  } else {
    smoothed_pelvis_y_ += (raw_pelvis_drop - smoothed_pelvis_y_) * alpha;
    smoothed_left_y_ += (desired_l_y - smoothed_left_y_) * alpha;
    smoothed_right_y_ += (desired_r_y - smoothed_right_y_) * alpha;
  }

  FootLockOutput out{};
  out.pelvis_offset_y = smoothed_pelvis_y_;
  out.target_left_foot = {
      input.animated_left_foot.x, smoothed_left_y_, input.animated_left_foot.z};
  out.target_right_foot = {
      input.animated_right_foot.x, smoothed_right_y_, input.animated_right_foot.z};
  out.ankle_tilt_left = input.left_in_stance_phase
                            ? compute_clamped_ankle_tilt(
                                  input.ground_normal_left,
                                  input.max_ankle_pitch_rad,
                                  input.max_ankle_roll_rad)
                            : RigQuat{};
  out.ankle_tilt_right = input.right_in_stance_phase
                             ? compute_clamped_ankle_tilt(
                                   input.ground_normal_right,
                                   input.max_ankle_pitch_rad,
                                   input.max_ankle_roll_rad)
                             : RigQuat{};
  out.left_locked = input.left_in_stance_phase;
  out.right_locked = input.right_in_stance_phase;
  return out;
}

std::array<RigQuat, 5> AaaCharacterRigSolver::solve_spine_head_aim(
    float desired_yaw_rad,
    float desired_pitch_rad,
    float dt,
    const SpineAimDistribution& dist) noexcept {
  const float step = std::clamp(dt, 0.0005f, 0.05f);
  const float clamped_yaw =
      std::clamp(desired_yaw_rad, -dist.max_total_yaw_rad, dist.max_total_yaw_rad);
  const float clamped_pitch =
      std::clamp(desired_pitch_rad, -dist.max_total_pitch_rad, dist.max_total_pitch_rad);

  const float max_delta = dist.max_angular_speed_rad_s * step;
  current_aim_yaw_ += std::clamp(clamped_yaw - current_aim_yaw_, -max_delta, max_delta);
  current_aim_pitch_ += std::clamp(clamped_pitch - current_aim_pitch_, -max_delta, max_delta);

  std::array<RigQuat, 5> bone_offsets{};
  for (std::size_t i = 0; i < 5; ++i) {
    const RigQuat q_yaw = RigQuat::from_axis_angle({0.0f, 1.0f, 0.0f},
                                                current_aim_yaw_ * dist.yaw_weights[i]);
    const RigQuat q_pitch = RigQuat::from_axis_angle({1.0f, 0.0f, 0.0f},
                                                  current_aim_pitch_ * dist.pitch_weights[i]);
    bone_offsets[i] = (q_yaw * q_pitch).normalized();
  }
  return bone_offsets;
}

void AaaCharacterRigSolver::step_spring_chain(
    std::vector<SpringBoneNode>& nodes,
    const RigVec3& wind_accel,
    float gravity_mps2,
    float dt,
    const std::vector<RigCapsuleCollider>& colliders) noexcept {
  if (nodes.size() < 2) {
    return;
  }
  const float step = std::clamp(dt, 0.0005f, 0.0333f);
  const float step_sq = step * step;

  for (auto& n : nodes) {
    if (n.pinned) {
      n.prev_position = n.position;
      continue;
    }
    const RigVec3 vel = (n.position - n.prev_position) * n.damping;
    n.prev_position = n.position;
    const RigVec3 accel = wind_accel + RigVec3{0.0f, -gravity_mps2 * n.gravity_scale, 0.0f};
    n.position = n.position + vel + accel * step_sq;
  }

  for (int iter = 0; iter < 3; ++iter) {
    for (std::size_t i = 1; i < nodes.size(); ++i) {
      auto& parent = nodes[i - 1];
      auto& child = nodes[i];
      const RigVec3 delta = child.position - parent.position;
      const float len = delta.length();
      if (len > 1e-5f) {
        const float diff = (len - child.rest_length) / len;
        const RigVec3 corr = delta * (diff * child.stiffness);
        if (parent.pinned) {
          child.position = child.position - corr;
        } else {
          parent.position = parent.position + corr * 0.25f;
          child.position = child.position - corr * 0.75f;
        }
      }

      if (!child.pinned) {
        for (const auto& cap : colliders) {
          const RigVec3 ab = cap.b - cap.a;
          const float ab_sq = ab.length_sq();
          const float t = (ab_sq > 1e-6f)
                              ? std::clamp((child.position - cap.a).dot(ab) / ab_sq, 0.0f, 1.0f)
                              : 0.0f;
          const RigVec3 closest = cap.a + ab * t;
          const RigVec3 push = child.position - closest;
          const float d = push.length();
          if (d < cap.radius) {
            const RigVec3 dir = (d > 1e-5f) ? (push * (1.0f / d)) : RigVec3{0.0f, 1.0f, 0.0f};
            child.position = closest + dir * cap.radius;
          }
        }
      }
    }
  }
}

} // namespace droj::core::rigging
