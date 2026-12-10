#include "droj/core/flow_field_nav.hpp"

#include <algorithm>
#include <cmath>
#include <limits>
#include <queue>

namespace droj::core::nav {

float Vec2f::length() const noexcept {
    return std::sqrt(x * x + y * y);
}

Vec2f Vec2f::normalized() const noexcept {
    const float len = length();
    if (len <= 1e-6f) return {0.0f, 0.0f};
    return {x / len, y / len};
}

FlowFieldNav::FlowFieldNav(int width, int height, float cell_size, Vec2f origin)
    : _width(std::max(1, width)),
      _height(std::max(1, height)),
      _cell_size(std::max(0.25f, cell_size)),
      _origin(origin),
      _cost_field(static_cast<std::size_t>(_width * _height), 1u),
      _integration_field(static_cast<std::size_t>(_width * _height), std::numeric_limits<std::uint32_t>::max()),
      _flow_field(static_cast<std::size_t>(_width * _height), Vec2f{0.0f, 0.0f}) {}

void FlowFieldNav::set_cost(int gx, int gy, std::uint8_t cost) {
    if (!in_bounds(gx, gy)) return;
    _cost_field[idx(gx, gy)] = cost;
}

std::uint8_t FlowFieldNav::get_cost(int gx, int gy) const noexcept {
    if (!in_bounds(gx, gy)) return 255u;
    return _cost_field[idx(gx, gy)];
}

void FlowFieldNav::clear_obstacles() {
    std::fill(_cost_field.begin(), _cost_field.end(), 1u);
}

void FlowFieldNav::world_to_grid(Vec2f world_pos, int& out_gx, int& out_gy) const noexcept {
    const float lx = (world_pos.x - _origin.x) / _cell_size;
    const float ly = (world_pos.y - _origin.y) / _cell_size;
    out_gx = std::clamp(static_cast<int>(std::floor(lx)), 0, _width - 1);
    out_gy = std::clamp(static_cast<int>(std::floor(ly)), 0, _height - 1);
}

void FlowFieldNav::build_flow_to_world_target(Vec2f world_target) {
    constexpr std::uint32_t INF = std::numeric_limits<std::uint32_t>::max();
    std::fill(_integration_field.begin(), _integration_field.end(), INF);

    int tx = 0;
    int ty = 0;
    world_to_grid(world_target, tx, ty);

    const int goal_idx = idx(tx, ty);
    _integration_field[goal_idx] = 0u;

    struct Node {
        std::uint32_t dist;
        int gx;
        int gy;
        bool operator>(const Node& o) const noexcept { return dist > o.dist; }
    };

    std::priority_queue<Node, std::vector<Node>, std::greater<Node>> pq;
    pq.push(Node{0u, tx, ty});

    constexpr int DX[4] = {1, -1, 0, 0};
    constexpr int DY[4] = {0, 0, 1, -1};

    while (!pq.empty()) {
        const Node cur = pq.top();
        pq.pop();

        if (cur.dist > _integration_field[idx(cur.gx, cur.gy)]) {
            continue;
        }

        for (int k = 0; k < 4; ++k) {
            const int nx = cur.gx + DX[k];
            const int ny = cur.gy + DY[k];
            if (!in_bounds(nx, ny)) continue;

            const std::uint8_t cell_cost = _cost_field[idx(nx, ny)];
            if (cell_cost == 255u) continue; // Непроходимое препятствие

            const std::uint32_t next_dist = cur.dist + static_cast<std::uint32_t>(cell_cost);
            const int n_idx = idx(nx, ny);
            if (next_dist < _integration_field[n_idx]) {
                _integration_field[n_idx] = next_dist;
                pq.push(Node{next_dist, nx, ny});
            }
        }
    }

    // Расчёт сглаженного вектора потока по 8-связной окрестности
    constexpr int KDX[8] = {1, -1, 0, 0, 1, -1, 1, -1};
    constexpr int KDY[8] = {0, 0, 1, -1, 1, 1, -1, -1};

    for (int gy = 0; gy < _height; ++gy) {
        for (int gx = 0; gx < _width; ++gx) {
            const int c_idx = idx(gx, gy);
            if (_integration_field[c_idx] == INF) {
                _flow_field[c_idx] = {0.0f, 0.0f};
                continue;
            }

            std::uint32_t best_dist = _integration_field[c_idx];
            int best_dx = 0;
            int best_dy = 0;

            for (int k = 0; k < 8; ++k) {
                const int nx = gx + KDX[k];
                const int ny = gy + KDY[k];
                if (!in_bounds(nx, ny)) continue;
                const std::uint32_t nd = _integration_field[idx(nx, ny)];
                if (nd < best_dist) {
                    best_dist = nd;
                    best_dx = KDX[k];
                    best_dy = KDY[k];
                }
            }

            _flow_field[c_idx] = Vec2f{static_cast<float>(best_dx), static_cast<float>(best_dy)}.normalized();
        }
    }
}

Vec2f FlowFieldNav::sample_flow(Vec2f world_pos) const noexcept {
    int gx = 0;
    int gy = 0;
    world_to_grid(world_pos, gx, gy);
    return _flow_field[idx(gx, gy)];
}

std::uint32_t FlowFieldNav::sample_integration(int gx, int gy) const noexcept {
    if (!in_bounds(gx, gy)) return std::numeric_limits<std::uint32_t>::max();
    return _integration_field[idx(gx, gy)];
}

Vec2f FlowFieldNav::compute_avoidance_velocity(
    const CrowdAgent& self,
    Vec2f preferred_dir,
    const std::vector<CrowdAgent>& neighbors,
    float time_horizon) const noexcept {
    Vec2f desired_vel = preferred_dir.normalized() * self.max_speed;
    Vec2f repulsion{0.0f, 0.0f};

    const float horizon = std::max(0.25f, time_horizon);
    for (const CrowdAgent& other : neighbors) {
        if (other.id == self.id) continue;

        const Vec2f rel_pos = other.position - self.position;
        const float dist = rel_pos.length();
        const float combined_r = self.radius + other.radius + 0.35f;

        if (dist < 1e-4f) {
            repulsion = repulsion + Vec2f{1.0f, 0.0f} * self.max_speed;
            continue;
        }

        const Vec2f rel_vel = desired_vel - other.velocity;
        const float proj_time = std::clamp(
            (rel_pos.x * rel_vel.x + rel_pos.y * rel_vel.y) / std::max(1e-4f, rel_vel.length_sq()),
            0.0f,
            horizon
        );

        const Vec2f closest_vec = rel_pos - rel_vel * proj_time;
        const float closest_dist = closest_vec.length();

        if (dist < combined_r) {
            const float overlap = (combined_r - dist) / combined_r;
            repulsion = repulsion - rel_pos.normalized() * (self.max_speed * (1.2f + overlap * 2.0f));
        } else if (closest_dist < combined_r) {
            const float urgency = (combined_r - closest_dist) / combined_r;
            repulsion = repulsion - closest_vec.normalized() * (self.max_speed * urgency * 1.15f);
        }
    }

    Vec2f result = desired_vel + repulsion;
    if (result.length() > self.max_speed) {
        result = result.normalized() * self.max_speed;
    }
    return result;
}

} // namespace droj::core::nav
