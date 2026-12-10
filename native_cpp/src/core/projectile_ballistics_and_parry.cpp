#include "droj/core/projectile_ballistics_and_parry.hpp"
#include <algorithm>
#include <cmath>

namespace droj::core {

BallisticVec3 ProjectileBallisticsSolver::compute_acceleration(
    const ProjectileState& proj,
    const BallisticVec3& vel) const noexcept {
  const BallisticVec3 rel_vel = vel - wind_velocity_;
  const float speed = rel_vel.length();
  const float drag_factor =
      (0.5f * air_density_ * proj.config.drag_coefficient * proj.config.cross_section_m2) /
      std::max(0.005f, proj.config.mass_kg);

  BallisticVec3 accel{0.0f, -proj.config.gravity_mps2, 0.0f};
  if (speed > 1e-4f) {
    accel = accel - rel_vel * (drag_factor * speed);
  }
  if (std::abs(proj.spin_rad_per_sec) > 1e-3f) {
    const BallisticVec3 magnus = proj.spin_axis.cross(rel_vel) *
                                 (proj.config.magnus_spin_coeff * proj.spin_rad_per_sec);
    accel = accel + magnus;
  }
  return accel;
}

void ProjectileBallisticsSolver::integrate_rk4(
    ProjectileState& proj,
    float dt) const noexcept {
  if (!proj.active) {
    return;
  }
  const float step = std::clamp(dt, 0.0005f, 0.05f);
  proj.prev_position = proj.position;

  const BallisticVec3 x1 = proj.position;
  const BallisticVec3 v1 = proj.velocity;
  const BallisticVec3 a1 = compute_acceleration(proj, v1);

  const BallisticVec3 v2 = v1 + a1 * (0.5f * step);
  const BallisticVec3 a2 = compute_acceleration(proj, v2);

  const BallisticVec3 v3 = v1 + a2 * (0.5f * step);
  const BallisticVec3 a3 = compute_acceleration(proj, v3);

  const BallisticVec3 v4 = v1 + a3 * step;
  const BallisticVec3 a4 = compute_acceleration(proj, v4);

  proj.position = x1 + (v1 + v2 * 2.0f + v3 * 2.0f + v4) * (step / 6.0f);
  proj.velocity = v1 + (a1 + a2 * 2.0f + a3 * 2.0f + a4) * (step / 6.0f);
  proj.elapsed_sec += step;
  if (proj.elapsed_sec >= proj.config.max_lifetime_sec) {
    proj.active = false;
  }
}

ProjectileStepResult ProjectileBallisticsSolver::resolve_surface_interaction(
    ProjectileState& proj,
    const ProjectileSurfaceHit& surface,
    bool defender_in_perfect_deflect_window) const noexcept {
  ProjectileStepResult res{};
  res.final_position = proj.position;
  res.final_velocity = proj.velocity;

  if (!proj.active) {
    res.outcome = ProjectileOutcome::Expired;
    return res;
  }
  if (!surface.hit) {
    res.outcome = ProjectileOutcome::InFlight;
    return res;
  }

  const float speed = proj.velocity.length();
  const BallisticVec3 incoming_dir = proj.velocity.normalized_or({0.0f, 0.0f, -1.0f});

  if (surface.is_deflect_blade_volume &&
      proj.config.can_be_blade_deflected &&
      defender_in_perfect_deflect_window) {
    const BallisticVec3 redirect =
        surface.blade_deflect_aim_dir.normalized_or(incoming_dir * -1.0f);
    proj.position = surface.hit_point + redirect * 0.12f;
    proj.prev_position = surface.hit_point;
    proj.velocity = redirect * std::max(speed * 1.15f, 24.0f);
    proj.owner_id = surface.target_id;
    proj.elapsed_sec = 0.0f;
    ++proj.bounce_count;
    res.outcome = ProjectileOutcome::DeflectedByBlade;
    res.final_position = proj.position;
    res.final_velocity = proj.velocity;
    return res;
  }

  if (surface.is_shield_volume) {
    const BallisticVec3 normal = surface.hit_normal.normalized_or({0.0f, 1.0f, 0.0f});
    const BallisticVec3 reflected = incoming_dir - normal * (2.0f * incoming_dir.dot(normal));
    proj.position = surface.hit_point + normal * 0.04f;
    proj.velocity = reflected * (speed * 0.35f);
    proj.active = false;
    res.outcome = ProjectileOutcome::BlockedByShield;
    res.delivered_poise_damage = proj.config.poise_damage * 0.75f;
    res.final_position = proj.position;
    res.final_velocity = proj.velocity;
    return res;
  }

  const BallisticVec3 normal = surface.hit_normal.normalized_or({0.0f, 1.0f, 0.0f});
  const float cos_grazing = std::clamp(std::abs(incoming_dir.dot(normal)), 0.0f, 1.0f);
  const float grazing_deg = std::asin(cos_grazing) * 57.2957795f;
  if (grazing_deg <= proj.config.ricochet_max_incidence_deg &&
      proj.bounce_count < 2 &&
      speed > 12.0f) {
    const BallisticVec3 reflected = incoming_dir - normal * (2.0f * incoming_dir.dot(normal));
    proj.position = surface.hit_point + normal * 0.03f;
    proj.prev_position = surface.hit_point;
    proj.velocity = reflected * (speed * 0.62f);
    ++proj.bounce_count;
    res.outcome = ProjectileOutcome::Ricocheted;
    res.final_position = proj.position;
    res.final_velocity = proj.velocity;
    return res;
  }

  float zone_mult = 1.0f;
  if (surface.zone == combat::HitZoneType::Head) {
    zone_mult = 1.85f;
  } else if (surface.zone == combat::HitZoneType::Limb) {
    zone_mult = 0.75f;
  }
  const float effective_armor =
      std::max(0.0f, surface.armor_thickness_m * (1.0f - proj.config.armor_penetration));
  const float armor_mitigation = 1.0f / (1.0f + effective_armor * 14.0f);
  const float speed_ratio = std::clamp(speed / 35.0f, 0.35f, 1.45f);

  proj.position = surface.hit_point;
  proj.active = false;
  res.outcome = ProjectileOutcome::Impacted;
  res.final_position = surface.hit_point;
  res.final_velocity = {0.0f, 0.0f, 0.0f};
  res.delivered_damage = proj.config.base_damage * zone_mult * armor_mitigation * speed_ratio;
  res.delivered_poise_damage = proj.config.poise_damage * armor_mitigation * speed_ratio;
  res.pinned_to_target = (proj.config.kind == ProjectileKind::Arrow ||
                          proj.config.kind == ProjectileKind::HeavyBolt ||
                          proj.config.kind == ProjectileKind::SiegeJavelin);
  return res;
}

BallisticVec3 ProjectileBallisticsSolver::compute_ballistic_lead_velocity(
    const BallisticVec3& muzzle,
    const BallisticVec3& target_pos,
    const BallisticVec3& target_vel,
    float launch_speed,
    float gravity_mps2) noexcept {
  const float v = std::max(5.0f, launch_speed);
  BallisticVec3 aim_pos = target_pos;
  for (int i = 0; i < 2; ++i) {
    const float dist = (aim_pos - muzzle).length();
    const float tof = dist / v;
    aim_pos = target_pos + target_vel * tof;
    aim_pos.y += 0.5f * gravity_mps2 * tof * tof;
  }
  return (aim_pos - muzzle).normalized_or({0.0f, 0.0f, -1.0f}) * v;
}

} // namespace droj::core
