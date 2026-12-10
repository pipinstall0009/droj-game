#pragma once

#include <array>
#include <cmath>
#include <cstdint>
#include <vector>

namespace droj::core::rigging {

struct RigVec3 {
  float x{0.0f};
  float y{0.0f};
  float z{0.0f};

  [[nodiscard]] constexpr RigVec3 operator+(const RigVec3& o) const noexcept {
    return {x + o.x, y + o.y, z + o.z};
  }
  [[nodiscard]] constexpr RigVec3 operator-(const RigVec3& o) const noexcept {
    return {x - o.x, y - o.y, z - o.z};
  }
  [[nodiscard]] constexpr RigVec3 operator*(float s) const noexcept {
    return {x * s, y * s, z * s};
  }
  [[nodiscard]] constexpr float dot(const RigVec3& o) const noexcept {
    return x * o.x + y * o.y + z * o.z;
  }
  [[nodiscard]] constexpr float length_sq() const noexcept {
    return x * x + y * y + z * z;
  }
  [[nodiscard]] float length() const noexcept {
    return std::sqrt(length_sq());
  }
  [[nodiscard]] RigVec3 normalized_or(const RigVec3& fallback) const noexcept {
    const float len = length();
    if (len <= 1e-6f) {
      return fallback;
    }
    const float inv = 1.0f / len;
    return {x * inv, y * inv, z * inv};
  }
};

struct RigQuat {
  float x{0.0f};
  float y{0.0f};
  float z{0.0f};
  float w{1.0f};

  [[nodiscard]] RigQuat normalized() const noexcept {
    const float len = std::sqrt(x * x + y * y + z * z + w * w);
    if (len <= 1e-6f) {
      return {0.0f, 0.0f, 0.0f, 1.0f};
    }
    const float inv = 1.0f / len;
    return {x * inv, y * inv, z * inv, w * inv};
  }

  [[nodiscard]] constexpr RigQuat operator*(const RigQuat& o) const noexcept {
    return {
        w * o.x + x * o.w + y * o.z - z * o.y,
        w * o.y - x * o.z + y * o.w + z * o.x,
        w * o.z + x * o.y - y * o.x + z * o.w,
        w * o.w - x * o.x - y * o.y - z * o.z};
  }

  [[nodiscard]] static RigQuat from_axis_angle(const RigVec3& axis, float rad) noexcept {
    const RigVec3 a = axis.normalized_or({0.0f, 1.0f, 0.0f});
    const float half = 0.5f * rad;
    const float s = std::sin(half);
    return {a.x * s, a.y * s, a.z * s, std::cos(half)};
  }
};

struct SwingTwistResult {
  RigQuat swing{};
  RigQuat twist{};
  float twist_angle_rad{0.0f};
};

struct TwistDispersionChain {
  std::array<float, 3> weights{0.333f, 0.667f, 1.0f};
  float max_twist_rad{2.61799f};
};

struct FootLockInput {
  RigVec3 animated_left_foot{};
  RigVec3 animated_right_foot{};
  float ground_height_left{0.0f};
  float ground_height_right{0.0f};
  RigVec3 ground_normal_left{0.0f, 1.0f, 0.0f};
  RigVec3 ground_normal_right{0.0f, 1.0f, 0.0f};
  bool left_in_stance_phase{true};
  bool right_in_stance_phase{true};
  float max_pelvis_drop_m{0.38f};
  float max_ankle_pitch_rad{0.55f};
  float max_ankle_roll_rad{0.35f};
  float dt{0.016f};
};

struct FootLockOutput {
  float pelvis_offset_y{0.0f};
  RigVec3 target_left_foot{};
  RigVec3 target_right_foot{};
  RigQuat ankle_tilt_left{};
  RigQuat ankle_tilt_right{};
  bool left_locked{false};
  bool right_locked{false};
};

struct SpineAimDistribution {
  std::array<float, 5> yaw_weights{0.12f, 0.16f, 0.22f, 0.20f, 0.30f};
  std::array<float, 5> pitch_weights{0.10f, 0.15f, 0.20f, 0.22f, 0.33f};
  float max_total_yaw_rad{1.45f};
  float max_total_pitch_rad{1.05f};
  float max_angular_speed_rad_s{8.5f};
};

struct RigCapsuleCollider {
  RigVec3 a{};
  RigVec3 b{};
  float radius{0.14f};
};

struct SpringBoneNode {
  RigVec3 position{};
  RigVec3 prev_position{};
  float rest_length{0.12f};
  float stiffness{0.78f};
  float damping{0.92f};
  float gravity_scale{1.0f};
  bool pinned{false};
};

class AaaCharacterRigSolver {
public:
  [[nodiscard]] static SwingTwistResult decompose_swing_twist(
      const RigQuat& rotation,
      const RigVec3& twist_axis) noexcept;

  [[nodiscard]] static std::array<RigQuat, 3> compute_twist_dispersion(
      const RigQuat& distal_local_rot,
      const RigVec3& twist_axis,
      const TwistDispersionChain& chain) noexcept;

  [[nodiscard]] FootLockOutput solve_pelvis_and_foot_lock(
      const FootLockInput& input) noexcept;

  [[nodiscard]] std::array<RigQuat, 5> solve_spine_head_aim(
      float desired_yaw_rad,
      float desired_pitch_rad,
      float dt,
      const SpineAimDistribution& dist) noexcept;

  static void step_spring_chain(
      std::vector<SpringBoneNode>& nodes,
      const RigVec3& wind_accel,
      float gravity_mps2,
      float dt,
      const std::vector<RigCapsuleCollider>& colliders) noexcept;

private:
  [[nodiscard]] static RigQuat compute_clamped_ankle_tilt(
      const RigVec3& ground_normal,
      float max_pitch_rad,
      float max_roll_rad) noexcept;

  float smoothed_pelvis_y_{0.0f};
  float smoothed_left_y_{0.0f};
  float smoothed_right_y_{0.0f};
  float current_aim_yaw_{0.0f};
  float current_aim_pitch_{0.0f};
  bool initialized_{false};
};

} // namespace droj::core::rigging
