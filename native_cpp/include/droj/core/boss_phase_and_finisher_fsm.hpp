#pragma once

#include "droj/core/swept_melee_collision.hpp"
#include <cstdint>
#include <vector>

namespace droj::core {

enum class BossPhase : std::uint8_t {
  Phase1_Duelist = 0,
  Phase2_AshAwakened = 1,
  Phase3_Desperation = 2
};

enum class BossActionType : std::uint8_t {
  Idle = 0,
  LightSlashCombo = 1,
  GapCloserThrust = 2,
  PerilousSweep = 3,
  SpinningWhirl = 4,
  PhaseTransitionNova = 5,
  StaggeredVulnerable = 6
};

enum class FinisherKind : std::uint8_t {
  None = 0,
  FrontRiposte = 1,
  BackstabExecute = 2,
  DeathblowPhaseBreak = 3
};

struct BossMoveSpec {
  BossActionType action{BossActionType::LightSlashCombo};
  float min_range_m{0.0f};
  float max_range_m{3.2f};
  float cooldown_sec{2.5f};
  float stamina_cost{20.0f};
  float duration_sec{1.4f};
  BossPhase min_phase{BossPhase::Phase1_Duelist};
  bool unblockable{false};
};

struct FinisherChoreographyState {
  FinisherKind kind{FinisherKind::None};
  bool active{false};
  std::uint64_t attacker_id{0};
  std::uint64_t victim_id{0};
  float elapsed_sec{0.0f};
  float total_duration_sec{1.85f};
  float first_hit_time_sec{0.45f};
  float final_hit_time_sec{1.32f};
  bool first_hit_delivered{false};
  bool final_hit_delivered{false};
  combat::Vec3c attacker_locked_pos{};
  combat::Vec3c victim_locked_pos{};
  float locked_yaw_rad{0.0f};
  float total_damage{180.0f};
};

struct BossStepInput {
  float dt{0.016f};
  float hp_ratio{1.0f};
  float posture_ratio{0.0f};
  float distance_to_player_m{3.0f};
  bool player_healing_estus{false};
  bool player_guard_broken{false};
};

struct BossStepOutput {
  BossPhase current_phase{BossPhase::Phase1_Duelist};
  bool phase_just_changed{false};
  BossActionType chosen_action{BossActionType::Idle};
  bool started_new_action{false};
  bool punish_heal_triggered{false};
};

class BossPhaseAndFinisherFsm {
public:
  void register_move(const BossMoveSpec& spec);
  void reset(std::uint64_t seed = 0x5EEDBEEFULL) noexcept;

  [[nodiscard]] BossStepOutput step_boss(const BossStepInput& input) noexcept;

  [[nodiscard]] bool try_begin_finisher(
      FinisherKind kind,
      std::uint64_t attacker_id,
      std::uint64_t victim_id,
      const combat::Vec3c& victim_pos,
      float victim_forward_yaw_rad,
      float stand_offset_m,
      float total_damage) noexcept;

  [[nodiscard]] float step_finisher(float dt) noexcept;

  [[nodiscard]] BossPhase current_phase() const noexcept { return phase_; }
  [[nodiscard]] const FinisherChoreographyState& finisher_state() const noexcept {
    return finisher_;
  }

private:
  std::uint64_t next_rng() noexcept;

  struct MoveSlot {
    BossMoveSpec spec{};
    float cooldown_remaining{0.0f};
  };

  std::vector<MoveSlot> moves_{};
  BossPhase phase_{BossPhase::Phase1_Duelist};
  BossActionType active_action_{BossActionType::Idle};
  float action_timer_{0.0f};
  float stamina_{100.0f};
  float max_stamina_{100.0f};
  std::uint64_t rng_state_{0x5EEDBEEFULL};
  FinisherChoreographyState finisher_{};
};

} // namespace droj::core
