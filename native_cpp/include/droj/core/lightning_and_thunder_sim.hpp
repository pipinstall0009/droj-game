#pragma once

#include <cstdint>
#include <vector>

namespace droj::core::visual {

struct PendingThunderEvent {
    float distance_m{400.0f};
    float remaining_sec{1.2f};
    float intensity{1.0f};
};

class ArcticStormFxScheduler {
public:
    static constexpr float kColdSoundSpeedMs = 324.0f;

    float trigger_lightning(float distance_m, float intensity) noexcept;
    void step(float dt) noexcept;

    [[nodiscard]] float current_flash_energy() const noexcept { return flash_energy_; }
    [[nodiscard]] std::uint32_t pending_thunder_count() const noexcept {
        return static_cast<std::uint32_t>(pending_.size());
    }
    [[nodiscard]] std::uint32_t arrived_thunder_count() const noexcept { return arrived_total_; }

private:
    float flash_energy_{0.0f};
    std::vector<PendingThunderEvent> pending_;
    std::uint32_t arrived_total_{0u};
};

} // namespace droj::core::visual
