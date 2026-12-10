#pragma once

#include <cstdint>
#include <vector>

namespace droj::core::visual {

class SnowAccumulationGrid {
public:
    SnowAccumulationGrid(std::uint32_t width, std::uint32_t height, float cell_size_m = 0.5f);

    void deposit_snowfall(float dt, float blizzard_intensity, float wind_x, float wind_z) noexcept;
    void carve_footprint(float world_x, float world_z, float radius_m, float depth_m) noexcept;

    [[nodiscard]] float sample_snow_depth(float world_x, float world_z) const noexcept;
    [[nodiscard]] std::uint32_t width() const noexcept { return width_; }
    [[nodiscard]] std::uint32_t height() const noexcept { return height_; }
    [[nodiscard]] float average_depth() const noexcept;

private:
    std::uint32_t width_{64u};
    std::uint32_t height_{64u};
    float cell_size_m_{0.5f};
    std::vector<float> depth_m_;
};

} // namespace droj::core::visual
