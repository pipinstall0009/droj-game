#include "droj/core/lightning_and_thunder_sim.hpp"

#include <algorithm>

namespace droj::core::visual {

float ArcticStormFxScheduler::trigger_lightning(float distance_m, float intensity) noexcept {
    const float d = std::clamp(distance_m, 40.0f, 3200.0f);
    const float p = std::clamp(intensity, 0.2f, 1.5f);
    flash_energy_ = 2.6f * p;
    const float delay_sec = d / kColdSoundSpeedMs;
    pending_.push_back({d, delay_sec, p});
    return delay_sec;
}

void ArcticStormFxScheduler::step(float dt) noexcept {
    const float clamped_dt = std::clamp(dt, 0.0f, 0.1f);
    if (flash_energy_ > 0.0f) {
        flash_energy_ = std::max(0.0f, flash_energy_ - clamped_dt * 11.5f);
    }

    for (auto& ev : pending_) {
        ev.remaining_sec -= clamped_dt;
        if (ev.remaining_sec <= 0.0f) {
            ++arrived_total_;
        }
    }

    pending_.erase(
        std::remove_if(pending_.begin(), pending_.end(), [](const PendingThunderEvent& ev) {
            return ev.remaining_sec <= 0.0f;
        }),
        pending_.end());
}

} // namespace droj::core::visual
