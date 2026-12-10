#include "droj/core/volumetric_cloud_and_snow_sim.hpp"

#include <algorithm>
#include <cmath>

namespace droj::core::visual {

SnowAccumulationGrid::SnowAccumulationGrid(std::uint32_t width, std::uint32_t height, float cell_size_m)
    : width_(std::max<std::uint32_t>(8u, width)),
      height_(std::max<std::uint32_t>(8u, height)),
      cell_size_m_(std::max(0.1f, cell_size_m)),
      depth_m_(static_cast<std::size_t>(width_) * height_, 0.25f) {}

void SnowAccumulationGrid::deposit_snowfall(
    float dt, float blizzard_intensity, float wind_x, float wind_z) noexcept {
    const float clamped_dt = std::clamp(dt, 0.0f, 0.1f);
    const float rate = std::clamp(blizzard_intensity, 0.0f, 1.0f) * 0.04f * clamped_dt;
    const float drift_bias = std::sin(wind_x * 0.3f + wind_z * 0.2f) * 0.25f + 1.0f;
    for (float& d : depth_m_) {
        d = std::clamp(d + rate * drift_bias, 0.0f, 1.2f);
    }
}

void SnowAccumulationGrid::carve_footprint(
    float world_x, float world_z, float radius_m, float depth_m) noexcept {
    const float cx = world_x / cell_size_m_;
    const float cz = world_z / cell_size_m_;
    const int r_cells = std::max(1, static_cast<int>(std::ceil(radius_m / cell_size_m_)));
    const int icx = static_cast<int>(std::floor(cx));
    const int icz = static_cast<int>(std::floor(cz));

    for (int z = std::max(0, icz - r_cells); z <= std::min<int>(static_cast<int>(height_) - 1, icz + r_cells); ++z) {
        for (int x = std::max(0, icx - r_cells); x <= std::min<int>(static_cast<int>(width_) - 1, icx + r_cells); ++x) {
            const float dx = (static_cast<float>(x) - cx) * cell_size_m_;
            const float dz = (static_cast<float>(z) - cz) * cell_size_m_;
            const float dist2 = dx * dx + dz * dz;
            const float r2 = radius_m * radius_m;
            if (dist2 < r2) {
                const float falloff = 1.0f - (dist2 / std::max(0.0001f, r2));
                const std::size_t idx = static_cast<std::size_t>(z) * width_ + static_cast<std::size_t>(x);
                depth_m_[idx] = std::max(0.0f, depth_m_[idx] - depth_m * falloff);
            }
        }
    }
}

float SnowAccumulationGrid::sample_snow_depth(float world_x, float world_z) const noexcept {
    const int ix = std::clamp(static_cast<int>(std::floor(world_x / cell_size_m_)), 0, static_cast<int>(width_) - 1);
    const int iz = std::clamp(static_cast<int>(std::floor(world_z / cell_size_m_)), 0, static_cast<int>(height_) - 1);
    return depth_m_[static_cast<std::size_t>(iz) * width_ + static_cast<std::size_t>(ix)];
}

float SnowAccumulationGrid::average_depth() const noexcept {
    if (depth_m_.empty()) {
        return 0.0f;
    }
    double sum = 0.0;
    for (float d : depth_m_) {
        sum += static_cast<double>(d);
    }
    return static_cast<float>(sum / static_cast<double>(depth_m_.size()));
}

} // namespace droj::core::visual
