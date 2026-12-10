#include "droj/core/lod_and_culling_grid.hpp"

#include <algorithm>
#include <cmath>

namespace droj::core::visual {

void LodAndLightBudgeter::set_frustum_planes(const std::array<FrustumPlane, 6>& planes) noexcept {
    planes_ = planes;
    has_frustum_ = true;
}

bool LodAndLightBudgeter::is_aabb_visible(
    float min_x, float min_y, float min_z,
    float max_x, float max_y, float max_z) const noexcept {
    if (!has_frustum_) {
        return true;
    }
    for (const auto& pl : planes_) {
        // Positive vertex (p-vertex) along plane normal
        const float px = (pl.nx >= 0.0f) ? max_x : min_x;
        const float py = (pl.ny >= 0.0f) ? max_y : min_y;
        const float pz = (pl.nz >= 0.0f) ? max_z : min_z;
        if (pl.nx * px + pl.ny * py + pl.nz * pz + pl.d < 0.0f) {
            return false;
        }
    }
    return true;
}

std::uint8_t LodAndLightBudgeter::select_lod_with_hysteresis(
    std::uint8_t current_lod,
    float distance_m,
    const LodThresholds& thresholds) const noexcept {
    const float h = std::max(0.0f, thresholds.hysteresis_m);
    const float d = std::max(0.0f, distance_m);

    if (d >= thresholds.cull_max_dist) {
        return 255u; // Culled
    }

    switch (current_lod) {
        case 0u:
            if (d > thresholds.lod0_max_dist + h) {
                return (d > thresholds.lod1_max_dist + h) ? 2u : 1u;
            }
            return 0u;
        case 1u:
            if (d < thresholds.lod0_max_dist - h) {
                return 0u;
            }
            if (d > thresholds.lod1_max_dist + h) {
                return (d > thresholds.lod2_max_dist + h) ? 3u : 2u;
            }
            return 1u;
        case 2u:
            if (d < thresholds.lod1_max_dist - h) {
                return 1u;
            }
            if (d > thresholds.lod2_max_dist + h) {
                return 3u;
            }
            return 2u;
        default:
            if (d < thresholds.lod0_max_dist) return 0u;
            if (d < thresholds.lod1_max_dist) return 1u;
            if (d < thresholds.lod2_max_dist) return 2u;
            return 3u;
    }
}

std::vector<BudgetedLight> LodAndLightBudgeter::select_active_lights(
    const std::vector<LightCandidate>& candidates,
    float cam_x, float cam_y, float cam_z,
    std::uint32_t max_active_lights,
    std::uint32_t max_shadow_lights) const {
    struct ScoredLight {
        std::uint32_t id;
        float score;
        float fade;
        float base_energy;
        bool wants_shadow;
    };

    std::vector<ScoredLight> scored;
    scored.reserve(candidates.size());

    for (const auto& c : candidates) {
        const float dx = c.x - cam_x;
        const float dy = c.y - cam_y;
        const float dz = c.z - cam_z;
        const float dist = std::sqrt(dx * dx + dy * dy + dz * dz);
        const float max_vis_dist = std::max(4.0f, c.range_m * 4.5f);
        if (dist >= max_vis_dist) {
            continue;
        }
        const float fade = std::clamp(1.0f - (dist / max_vis_dist), 0.0f, 1.0f);
        const float score = (c.base_energy * c.priority_weight * fade) / (1.0f + dist * 0.12f);
        scored.push_back({c.id, score, fade, c.base_energy, c.casts_shadow});
    }

    std::sort(scored.begin(), scored.end(), [](const ScoredLight& a, const ScoredLight& b) {
        return a.score > b.score;
    });

    const std::size_t keep = std::min<std::size_t>(scored.size(), max_active_lights);
    std::vector<BudgetedLight> out;
    out.reserve(keep);

    std::uint32_t shadow_used = 0u;
    for (std::size_t i = 0; i < keep; ++i) {
        bool shadow = false;
        if (scored[i].wants_shadow && shadow_used < max_shadow_lights) {
            shadow = true;
            ++shadow_used;
        }
        out.push_back({
            scored[i].id,
            scored[i].base_energy * scored[i].fade,
            shadow,
        });
    }
    return out;
}

} // namespace droj::core::visual
