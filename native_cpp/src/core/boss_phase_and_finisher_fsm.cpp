#include "droj/core/boss_phase_and_finisher_fsm.hpp"
#include <algorithm>
#include <cmath>

namespace droj::core {

void BossPhaseAndFinisherFsm::register_move(const BossMoveSpec& spec) {
  moves_.push_back({spec, 0.0f});
}

void BossPhaseAndFinisherFsm::reset(std::uint64_t seed) noexcept {
  phase_ = BossPhase::Phase1_Duelist;
  active_action_ = BossActionType::Idle;
  action_timer_ = 0.0f;
  stamina_ = max_stamina_;
  rng_state_ = (seed == 0ULL) ? 0x5EEDBEEFULL : seed;
  finisher_ = FinisherChoreographyState{};
  for (auto& slot : moves_) {
    slot.cooldown_remaining = 0.0f;
  }
}

std::uint64_t BossPhaseAndFinisherFsm::next_rng() noexcept {
  rng_state_ += 0x9E3779B97F4A7C15ULL;
  std::uint64_t z = rng_state_;
  z = (z ^ (z >> 30U)) * 0xBF58476D1CE4E5B9ULL;
  z = (z ^ (z >> 27U)) * 0x94D049BB133111EBULL;
  return z ^ (z >> 31U);
}

BossStepOutput BossPhaseAndFinisherFsm::step_boss(const BossStepInput& input) noexcept {
  const float dt = std::clamp(input.dt, 0.0f, 0.05f);
  BossStepOutput out{};

  for (auto& slot : moves_) {
    slot.cooldown_remaining = std::max(0.0f, slot.cooldown_remaining - dt);
  }

  BossPhase desired_phase = BossPhase::Phase1_Duelist;
  if (input.hp_ratio <= 0.30f) {
    desired_phase = BossPhase::Phase3_Desperation;
  } else if (input.hp_ratio <= 0.65f) {
    desired_phase = BossPhase::Phase2_AshAwakened;
  }

  if (desired_phase > phase_) {
    phase_ = desired_phase;
    active_action_ = BossActionType::PhaseTransitionNova;
    action_timer_ = 2.1f;
    stamina_ = max_stamina_;
    out.phase_just_changed = true;
    out.started_new_action = true;
    out.current_phase = phase_;
    out.chosen_action = active_action_;
    return out;
  }
  out.current_phase = phase_;

  if (input.posture_ratio >= 1.0f) {
    active_action_ = BossActionType::StaggeredVulnerable;
    action_timer_ = 2.4f;
    out.chosen_action = active_action_;
    return out;
  }

  if (action_timer_ > 0.0f) {
    action_timer_ = std::max(0.0f, action_timer_ - dt);
    if (action_timer_ == 0.0f) {
      active_action_ = BossActionType::Idle;
    }
    out.chosen_action = active_action_;
    return out;
  }

  stamina_ = std::min(max_stamina_, stamina_ + 22.0f * dt);

  if (input.player_healing_estus && input.distance_to_player_m > 3.2f) {
    for (auto& slot : moves_) {
      if (slot.spec.action == BossActionType::GapCloserThrust &&
          slot.spec.min_phase <= phase_ &&
          slot.cooldown_remaining <= 0.0f &&
          stamina_ >= slot.spec.stamina_cost) {
        stamina_ -= slot.spec.stamina_cost;
        slot.cooldown_remaining = slot.spec.cooldown_sec;
        active_action_ = slot.spec.action;
        action_timer_ = slot.spec.duration_sec;
        out.chosen_action = active_action_;
        out.started_new_action = true;
        out.punish_heal_triggered = true;
        return out;
      }
    }
  }

  std::vector<std::size_t> candidates{};
  candidates.reserve(moves_.size());
  for (std::size_t i = 0; i < moves_.size(); ++i) {
    const auto& s = moves_[i];
    if (s.spec.min_phase <= phase_ &&
        s.cooldown_remaining <= 0.0f &&
        stamina_ >= s.spec.stamina_cost &&
        input.distance_to_player_m >= s.spec.min_range_m &&
        input.distance_to_player_m <= s.spec.max_range_m) {
      candidates.push_back(i);
    }
  }

  if (!candidates.empty()) {
    const std::size_t pick_idx = candidates[static_cast<std::size_t>(next_rng() % candidates.size())];
    auto& chosen = moves_[pick_idx];
    stamina_ -= chosen.spec.stamina_cost;
    chosen.cooldown_remaining = chosen.spec.cooldown_sec;
    active_action_ = chosen.spec.action;
    action_timer_ = chosen.spec.duration_sec;
    out.chosen_action = active_action_;
    out.started_new_action = true;
    return out;
  }

  out.chosen_action = BossActionType::Idle;
  return out;
}

bool BossPhaseAndFinisherFsm::try_begin_finisher(
    FinisherKind kind,
    std::uint64_t attacker_id,
    std::uint64_t victim_id,
    const combat::Vec3c& victim_pos,
    float victim_forward_yaw_rad,
    float stand_offset_m,
    float total_damage) noexcept {
  if (finisher_.active || kind == FinisherKind::None) {
    return false;
  }
  finisher_ = FinisherChoreographyState{};
  finisher_.kind = kind;
  finisher_.active = true;
  finisher_.attacker_id = attacker_id;
  finisher_.victim_id = victim_id;
  finisher_.victim_locked_pos = victim_pos;
  finisher_.total_damage = std::max(0.0f, total_damage);

  const float forward_x = std::sin(victim_forward_yaw_rad);
  const float forward_z = std::cos(victim_forward_yaw_rad);
  const float sign = (kind == FinisherKind::BackstabExecute) ? -1.0f : 1.0f;
  finisher_.attacker_locked_pos = {
      victim_pos.x + forward_x * stand_offset_m * sign,
      victim_pos.y,
      victim_pos.z + forward_z * stand_offset_m * sign};
  finisher_.locked_yaw_rad =
      (kind == FinisherKind::BackstabExecute)
          ? victim_forward_yaw_rad
          : victim_forward_yaw_rad + 3.14159265f;
  return true;
}

float BossPhaseAndFinisherFsm::step_finisher(float dt) noexcept {
  if (!finisher_.active) {
    return 0.0f;
  }
  const float step = std::clamp(dt, 0.0f, 0.05f);
  finisher_.elapsed_sec += step;
  float damage_this_tick = 0.0f;

  if (!finisher_.first_hit_delivered && finisher_.elapsed_sec >= finisher_.first_hit_time_sec) {
    finisher_.first_hit_delivered = true;
    damage_this_tick += finisher_.total_damage * 0.35f;
  }
  if (!finisher_.final_hit_delivered && finisher_.elapsed_sec >= finisher_.final_hit_time_sec) {
    finisher_.final_hit_delivered = true;
    damage_this_tick += finisher_.total_damage * 0.65f;
  }
  if (finisher_.elapsed_sec >= finisher_.total_duration_sec) {
    finisher_.active = false;
  }
  return damage_this_tick;
}

} // namespace droj::core
