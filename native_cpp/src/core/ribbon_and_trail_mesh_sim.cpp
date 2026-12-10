#include "droj/core/ribbon_and_trail_mesh_sim.hpp"

#include <algorithm>
#include <cmath>

namespace droj::core::visual {

WeaponTrailSplineBuilder::WeaponTrailSplineBuilder(std::uint32_t max_points, float lifetime_sec)
    : max_points_(std::max<std::uint32_t>(4u, max_points)),
      lifetime_sec_(std::max(0.05f, lifetime_sec)) {
    samples_.reserve(max_points_);
}

float WeaponTrailSplineBuilder::catmull_rom(float p0, float p1, float p2, float p3, float t) noexcept {
    const float t2 = t * t;
    const float t3 = t2 * t;
    return 0.5f * ((2.0f * p1) +
                   (-p0 + p2) * t +
                   (2.0f * p0 - 5.0f * p1 + 4.0f * p2 - p3) * t2 +
                   (-p0 + 3.0f * p1 - 3.0f * p2 + p3) * t3);
}

void WeaponTrailSplineBuilder::push_sample(
    float bx, float by, float bz,
    float tx, float ty, float tz) noexcept {
    if (samples_.size() >= max_points_) {
        samples_.erase(samples_.begin());
    }
    samples_.push_back({bx, by, bz, tx, ty, tz, 0.0f});
}

void WeaponTrailSplineBuilder::step(float dt) noexcept {
    const float clamped_dt = std::clamp(dt, 0.0f, 0.05f);
    for (auto& s : samples_) {
        s.age_sec += clamped_dt;
    }
    samples_.erase(
        std::remove_if(samples_.begin(), samples_.end(), [this](const RibbonControlPoint& s) {
            return s.age_sec >= lifetime_sec_;
        }),
        samples_.end());
}

void WeaponTrailSplineBuilder::clear() noexcept {
    samples_.clear();
}

void WeaponTrailSplineBuilder::build_triangle_strip_vertices(
    std::vector<RibbonVertex>& out_vertices,
    std::uint32_t subdivisions_per_segment) const {
    out_vertices.clear();
    if (samples_.size() < 2u) {
        return;
    }

    const std::uint32_t subdiv = std::clamp<std::uint32_t>(subdivisions_per_segment, 1u, 8u);
    const std::size_t n = samples_.size();
    const std::size_t total_steps = (n - 1u) * subdiv + 1u;
    out_vertices.reserve(total_steps * 2u);

    for (std::size_t seg = 0; seg < n - 1u; ++seg) {
        const auto& p0 = samples_[(seg == 0u) ? 0u : (seg - 1u)];
        const auto& p1 = samples_[seg];
        const auto& p2 = samples_[seg + 1u];
        const auto& p3 = samples_[std::min(n - 1u, seg + 2u)];

        const std::uint32_t step_end = (seg == n - 2u) ? subdiv : (subdiv - 1u);
        for (std::uint32_t s = 0; s <= step_end; ++s) {
            const float t = static_cast<float>(s) / static_cast<float>(subdiv);
            const float u = (static_cast<float>(seg) + t) / static_cast<float>(n - 1u);

            const float bx = catmull_rom(p0.base_x, p1.base_x, p2.base_x, p3.base_x, t);
            const float by = catmull_rom(p0.base_y, p1.base_y, p2.base_y, p3.base_y, t);
            const float bz = catmull_rom(p0.base_z, p1.base_z, p2.base_z, p3.base_z, t);

            const float tx = catmull_rom(p0.tip_x, p1.tip_x, p2.tip_x, p3.tip_x, t);
            const float ty = catmull_rom(p0.tip_y, p1.tip_y, p2.tip_y, p3.tip_y, t);
            const float tz = catmull_rom(p0.tip_z, p1.tip_z, p2.tip_z, p3.tip_z, t);

            const float age = p1.age_sec + (p2.age_sec - p1.age_sec) * t;
            const float alpha = std::clamp(1.0f - (age / lifetime_sec_), 0.0f, 1.0f);

            const float dx = tx - bx;
            const float dy = ty - by;
            const float dz = tz - bz;
            const float len = std::max(0.0001f, std::sqrt(dx * dx + dy * dy + dz * dz));
            const float nx = -dz / len;
            const float nz = dx / len;

            out_vertices.push_back({bx, by, bz, nx, 0.0f, nz, u, 0.0f, alpha});
            out_vertices.push_back({tx, ty, tz, nx, 0.0f, nz, u, 1.0f, alpha});
        }
    }
}

} // namespace droj::core::visual
