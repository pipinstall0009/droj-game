#pragma once

#include "droj/core/swept_melee_collision.hpp"
#include <cmath>
#include <cstdint>

namespace droj::core {

struct BallisticVec3 {
  float x{0.0f};
  float y{0.0f};
  float z{0.0f};

  [[nodiscard]] constexpr BallisticVec3 operator+(const BallisticVec3& o) const noexcept {
    return {x + o.x, y + o.y, z + o.z};
  }
  [[nodiscard]] constexpr BallisticVec3 operator-(const BallisticVec3& o) const noexcept {
    return {x - o.x, y - o.y, z - o.z};
  }
  [[nodiscard]] constexpr BallisticVec3 operator*(float s) const noexcept {
    return {x * s, y * s, z * s};
  }
  [[nodiscard]] constexpr float dot(const BallisticVec3& o) const noexcept {
    return x * o.x + y * o.y + z * o.z;
  }
  [[nodiscard]] constexpr BallisticVec3 cross(const BallisticVec3& o) const noexcept {
    return {y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x};
  }
  [[nodiscard]] float length() const noexcept {
    return std::sqrt(x * x + y * y + z * z);
  }
  [[nodiscard]] BallisticVec3 normalized_or(const BallisticVec3& fallback) const noexcept {
    const float len = length();
    if (len <= 1e-6f) {
      return fallback;
    }
    const float inv = 1.0f / len;
    return {x * inv, y * inv, z * inv};
  }
};

enum class ProjectileKind : std::uint8_t {
  Arrow = 0,
  HeavyBolt = 1,
  ThrowingKnife = 2,
  AshShard = 3,
  SiegeJavelin = 4
};

enum class ProjectileOutcome : std::uint8_t {
  InFlight = 0,
  Impacted = 1,
  DeflectedByBlade = 2,
  BlockedByShield = 3,
  Ricocheted = 4,
  Expired = 5
};

struct ProjectileConfig {
  ProjectileKind kind{ProjectileKind::Arrow};
  float mass_kg{0.045f};
  float drag_coefficient{0.28f};
  float cross_section_m2{0.00018f};
  float gravity_mps2{9.81f};
  float magnus_spin_coeff{0.004f};
  float base_damage{28.0f};
  float armor_penetration{0.35f};
  float poise_damage{18.0f};
  float max_lifetime_sec{6.5f};
  float radius_m{0.035f};
  float ricochet_max_incidence_deg{18.0f};
  bool can_be_blade_deflected{true};
};

struct ProjectileState {
  std::uint64_t id{0};
  std::uint64_t owner_id{0};
  ProjectileConfig config{};
  BallisticVec3 position{};
  BallisticVec3 prev_position{};
  BallisticVec3 velocity{};
  BallisticVec3 spin_axis{0.0f, 1.0f, 0.0f};
  float spin_rad_per_sec{0.0f};
  float elapsed_sec{0.0f};
  std::uint8_t bounce_count{0};
  bool active{true};
};

struct ProjectileSurfaceHit {
  bool hit{false};
  std::uint64_t target_id{0};
  combat::HitZoneType zone{combat::HitZoneType::Torso};
  BallisticVec3 hit_point{};
  BallisticVec3 hit_normal{0.0f, 1.0f, 0.0f};
  float hit_fraction{1.0f};
  float armor_thickness_m{0.0f};
  bool is_deflect_blade_volume{false};
  BallisticVec3 blade_deflect_aim_dir{0.0f, 0.0f, -1.0f};
  bool is_shield_volume{false};
};

struct ProjectileStepResult {
  ProjectileOutcome outcome{ProjectileOutcome::InFlight};
  BallisticVec3 final_position{};
  BallisticVec3 final_velocity{};
  float delivered_damage{0.0f};
  float delivered_poise_damage{0.0f};
  bool pinned_to_target{false};
};

class ProjectileBallisticsSolver {
public:
  void set_air_density(float rho_kg_m3) noexcept { air_density_ = rho_kg_m3; }
  void set_wind_velocity(const BallisticVec3& wind) noexcept { wind_velocity_ = wind; }

  void integrate_rk4(ProjectileState& proj, float dt) const noexcept;

  [[nodiscard]] ProjectileStepResult resolve_surface_interaction(
      ProjectileState& proj,
      const ProjectileSurfaceHit& surface,
      bool defender_in_perfect_deflect_window) const noexcept;

  [[nodiscard]] static BallisticVec3 compute_ballistic_lead_velocity(
      const BallisticVec3& muzzle,
      const BallisticVec3& target_pos,
      const BallisticVec3& target_vel,
      float launch_speed,
      float gravity_mps2) noexcept;

private:
  [[nodiscard]] BallisticVec3 compute_acceleration(
      const ProjectileState& proj,
      const BallisticVec3& vel) const noexcept;

  float air_density_{1.225f};
  BallisticVec3 wind_velocity_{0.0f, 0.0f, 0.0f};
};

} // namespace droj::core
