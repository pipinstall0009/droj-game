#include "droj/core/posture_and_deflect_fsm.hpp"

#include <algorithm>
#include <cmath>

namespace droj::core::combat {

PostureAndDeflectFsm::PostureAndDeflectFsm(const PostureConfig& cfg)
    : cfg_(cfg), hp_(cfg.max_hp) {}

float PostureAndDeflectFsm::active_deflect_window_sec() const noexcept {
    // Sekiro-style spam penalty: mashing guard shrinks deflect window from 180ms down to 65ms
    const float penalty = static_cast<float>(std::min<std::uint32_t>(mash_count_, 4u)) * 0.028f;
    return std::max(cfg_.min_deflect_window_sec, cfg_.base_deflect_window_sec - penalty);
}

void PostureAndDeflectFsm::press_guard_or_deflect() noexcept {
    if (guard_break_timer_ > 0.0f) {
        return;
    }
    holding_guard_ = true;
    deflect_timer_ = active_deflect_window_sec();
    if (mash_penalty_timer_ > 0.0f) {
        ++mash_count_;
    }
    mash_penalty_timer_ = cfg_.mash_penalty_decay_sec;
}

void PostureAndDeflectFsm::release_guard() noexcept {
    holding_guard_ = false;
    deflect_timer_ = 0.0f;
}

void PostureAndDeflectFsm::set_hyper_armor(bool active, float poise_bonus) noexcept {
    hyper_armor_active_ = active;
    if (active) {
        current_poise_ = 50.0f + std::max(0.0f, poise_bonus);
    } else {
        current_poise_ = 50.0f;
    }
}

void PostureAndDeflectFsm::step(float dt) noexcept {
    const float clamped_dt = std::clamp(dt, 0.0f, 0.05f);
    time_since_hit_sec_ += clamped_dt;

    if (deflect_timer_ > 0.0f) {
        deflect_timer_ = std::max(0.0f, deflect_timer_ - clamped_dt);
    }
    if (mash_penalty_timer_ > 0.0f) {
        mash_penalty_timer_ = std::max(0.0f, mash_penalty_timer_ - clamped_dt);
        if (mash_penalty_timer_ == 0.0f) {
            mash_count_ = 0u;
        }
    }
    if (guard_break_timer_ > 0.0f) {
        guard_break_timer_ = std::max(0.0f, guard_break_timer_ - clamped_dt);
    }

    // Posture recovers faster when holding guard without being hit, slower at low HP
    if (time_since_hit_sec_ >= cfg_.posture_regen_delay_sec && guard_break_timer_ == 0.0f) {
        const float hp_ratio = std::clamp(hp_ / std::max(1.0f, cfg_.max_hp), 0.15f, 1.0f);
        const float guard_bonus = holding_guard_ ? 1.45f : 1.0f;
        const float regen = cfg_.posture_regen_per_sec * hp_ratio * guard_bonus * clamped_dt;
        posture_ = std::max(0.0f, posture_ - regen);
    }
}

StrikeResolution PostureAndDeflectFsm::resolve_incoming_strike(const IncomingStrike& strike) noexcept {
    StrikeResolution res;
    time_since_hit_sec_ = 0.0f;

    // 1. Perfect Deflect: never breaks defender posture even at 100%, deals posture damage to attacker
    if (!strike.unblockable && deflect_timer_ > 0.0f && guard_break_timer_ == 0.0f) {
        const float self_posture = strike.posture_damage * 0.25f;
        posture_ = std::min(cfg_.max_posture * 0.98f, posture_ + self_posture);
        res.outcome = DefenseOutcome::PerfectDeflect;
        res.hp_damage_taken = 0.0f;
        res.defender_posture_delta = self_posture;
        res.attacker_posture_damage = strike.posture_damage * 1.45f;
        res.hitstop_sec = 0.095f;
        return res;
    }

    // 2. Imperfect Guard Block: prevents HP damage, builds heavy posture, can Guard-Break!
    if (!strike.unblockable && holding_guard_ && guard_break_timer_ == 0.0f) {
        posture_ += strike.posture_damage;
        res.defender_posture_delta = strike.posture_damage;
        if (posture_ >= cfg_.max_posture) {
            posture_ = 0.0f;
            guard_break_timer_ = 1.65f;
            holding_guard_ = false;
            res.outcome = DefenseOutcome::GuardBroken;
            res.riposte_opened = true;
            res.hitstop_sec = 0.13f;
        } else {
            res.outcome = DefenseOutcome::GuardBlock;
            res.hitstop_sec = 0.045f;
        }
        return res;
    }

    // 3. Direct Hit (with or without Hyper-Armor trade)
    const float riposte_mult = (guard_break_timer_ > 0.0f) ? 1.75f : 1.0f;
    const float actual_dmg = strike.hp_damage * riposte_mult;
    hp_ = std::max(0.0f, hp_ - actual_dmg);
    posture_ = std::min(cfg_.max_posture, posture_ + strike.posture_damage * 0.55f);

    if (hyper_armor_active_ && strike.poise_damage < current_poise_) {
        current_poise_ -= strike.poise_damage;
        res.outcome = DefenseOutcome::HyperArmorTrade;
    } else {
        res.outcome = DefenseOutcome::UnblockedHit;
    }
    res.hp_damage_taken = actual_dmg;
    res.defender_posture_delta = strike.posture_damage * 0.55f;
    res.hitstop_sec = 0.065f;
    guard_break_timer_ = 0.0f;
    return res;
}

} // namespace droj::core::combat
