#pragma once

#include <array>
#include <cstdint>
#include <vector>

namespace droj::core::visual {

struct FrustumPlane {
    float nx{0.0f};
    float ny{0.0f};
    float nz{0.0f};
    float d{0.0f};
};

struct LodThresholds {
    float lod0_max_dist{14.0f};
    float lod1_max_dist{34.0f};
    float lod2_max_dist{75.0f};
    float cull_max_dist{130.0f};
    float hysteresis_m{2.5f};
};

struct LightCandidate {
    std::uint32_t id{0u};
    float x{0.0f}, y{0.0f}, z{0.0f};
    float base_energy{1.0f};
    float range_m{8.0f};
    float priority_weight{1.0f};
    bool casts_shadow{false};
};

struct BudgetedLight {
    std::uint32_t id{0u};
    float effective_energy{0.0f};
    bool shadow_enabled{false};
};

class LodAndLightBudgeter {
public:
    LodAndLightBudgeter() = default;

    void set_frustum_planes(const std::array<FrustumPlane, 6>& planes) noexcept;
    [[nodiscard]] bool is_aabb_visible(
        float min_x, float min_y, float min_z,
        float max_x, float max_y, float max_z) const noexcept;

    [[nodiscard]] std::uint8_t select_lod_with_hysteresis(
        std::uint8_t current_lod,
        float distance_m,
        const LodThresholds& thresholds) const noexcept;

    [[nodiscard]] std::vector<BudgetedLight> select_active_lights(
        const std::vector<LightCandidate>& candidates,
        float cam_x, float cam_y, float cam_z,
        std::uint32_t max_active_lights = 12u,
        std::uint32_t max_shadow_lights = 4u) const;

private:
    std::array<FrustumPlane, 6> planes_{};
    bool has_frustum_{false};
};

} // namespace droj::core::visual
