#pragma once

#include <cstdint>
#include <vector>

namespace droj::core::visual {

struct RibbonControlPoint {
    float base_x{0.0f}, base_y{0.0f}, base_z{0.0f};
    float tip_x{0.0f}, tip_y{1.0f}, tip_z{0.0f};
    float age_sec{0.0f};
};

struct RibbonVertex {
    float x{0.0f}, y{0.0f}, z{0.0f};
    float nx{0.0f}, ny{1.0f}, nz{0.0f};
    float u{0.0f}, v{0.0f};
    float alpha{1.0f};
};

class WeaponTrailSplineBuilder {
public:
    explicit WeaponTrailSplineBuilder(std::uint32_t max_points = 32u, float lifetime_sec = 0.28f);

    void push_sample(
        float bx, float by, float bz,
        float tx, float ty, float tz) noexcept;
    void step(float dt) noexcept;
    void clear() noexcept;

    [[nodiscard]] std::uint32_t sample_count() const noexcept {
        return static_cast<std::uint32_t>(samples_.size());
    }

    void build_triangle_strip_vertices(
        std::vector<RibbonVertex>& out_vertices,
        std::uint32_t subdivisions_per_segment = 3u) const;

private:
    std::uint32_t max_points_{32u};
    float lifetime_sec_{0.28f};
    std::vector<RibbonControlPoint> samples_;

    [[nodiscard]] static float catmull_rom(float p0, float p1, float p2, float p3, float t) noexcept;
};

} // namespace droj::core::visual
