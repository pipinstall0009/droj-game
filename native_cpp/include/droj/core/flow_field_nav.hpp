#pragma once

#include <cstdint>
#include <vector>

namespace droj::core::nav {

struct Vec2f {
    float x{0.0f};
    float y{0.0f};

    [[nodiscard]] float length_sq() const noexcept { return x * x + y * y; }
    [[nodiscard]] float length() const noexcept;
    [[nodiscard]] Vec2f normalized() const noexcept;
    Vec2f operator+(const Vec2f& o) const noexcept { return {x + o.x, y + o.y}; }
    Vec2f operator-(const Vec2f& o) const noexcept { return {x - o.x, y - o.y}; }
    Vec2f operator*(float s) const noexcept { return {x * s, y * s}; }
};

struct CrowdAgent {
    std::uint32_t id{0};
    Vec2f position;
    Vec2f velocity;
    float radius{0.5f};
    float max_speed{4.5f};
};

/// Векторное поле потоковой навигации (Dijkstra Cost/Integration + Flow Field) + локальное уклонение (RVO/ORCA-style).
class FlowFieldNav {
public:
    FlowFieldNav(int width, int height, float cell_size, Vec2f origin = {0.0f, 0.0f});

    void set_cost(int gx, int gy, std::uint8_t cost);
    [[nodiscard]] std::uint8_t get_cost(int gx, int gy) const noexcept;
    void clear_obstacles();

    void build_flow_to_world_target(Vec2f world_target);
    [[nodiscard]] Vec2f sample_flow(Vec2f world_pos) const noexcept;
    [[nodiscard]] std::uint32_t sample_integration(int gx, int gy) const noexcept;

    [[nodiscard]] Vec2f compute_avoidance_velocity(
        const CrowdAgent& self,
        Vec2f preferred_dir,
        const std::vector<CrowdAgent>& neighbors,
        float time_horizon = 1.6f) const noexcept;

    [[nodiscard]] int width() const noexcept { return _width; }
    [[nodiscard]] int height() const noexcept { return _height; }
    [[nodiscard]] float cell_size() const noexcept { return _cell_size; }

private:
    [[nodiscard]] bool in_bounds(int gx, int gy) const noexcept {
        return gx >= 0 && gx < _width && gy >= 0 && gy < _height;
    }
    [[nodiscard]] int idx(int gx, int gy) const noexcept { return gy * _width + gx; }
    void world_to_grid(Vec2f world_pos, int& out_gx, int& out_gy) const noexcept;

    int _width{1};
    int _height{1};
    float _cell_size{1.0f};
    Vec2f _origin{0.0f, 0.0f};

    std::vector<std::uint8_t> _cost_field;
    std::vector<std::uint32_t> _integration_field;
    std::vector<Vec2f> _flow_field;
};

} // namespace droj::core::nav
