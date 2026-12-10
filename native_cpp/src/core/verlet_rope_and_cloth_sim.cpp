#include "droj/core/verlet_rope_and_cloth_sim.hpp"

#include <algorithm>
#include <cmath>

namespace droj::core::physics {

void VerletClothSim::build_grid(int cols, int rows, float spacing_x, float spacing_y, float top_width, float bottom_width) {
    _cols = std::max(2, cols);
    _rows = std::max(2, rows);
    const std::size_t total = static_cast<std::size_t>(_cols * _rows);

    _pos.assign(total, ClothVec3{});
    _prev_pos.assign(total, ClothVec3{});
    _pinned.assign(total, 0u);
    _constraints.clear();
    (void)spacing_x;

    for (int r = 0; r < _rows; ++r) {
        const float v = static_cast<float>(r) / static_cast<float>(_rows - 1);
        const float row_w = std::lerp(top_width, bottom_width, v);
        const float y = -static_cast<float>(r) * spacing_y;
        const float z = v * 0.14f;

        for (int c = 0; c < _cols; ++c) {
            const float u = static_cast<float>(c) / static_cast<float>(_cols - 1);
            const float x = (u - 0.5f) * row_w;
            const std::size_t idx = static_cast<std::size_t>(r * _cols + c);
            _pos[idx] = {x, y, z};
            _prev_pos[idx] = _pos[idx];
            if (r == 0) _pinned[idx] = 1u;
        }
    }

    auto add_link = [this](int a, int b, float stiff) {
        const ClothVec3 d = _pos[b] - _pos[a];
        const float len = std::sqrt(d.x * d.x + d.y * d.y + d.z * d.z);
        _constraints.push_back(DistanceConstraint{
            static_cast<std::uint32_t>(a),
            static_cast<std::uint32_t>(b),
            std::max(0.01f, len),
            stiff
        });
    };

    for (int r = 0; r < _rows; ++r) {
        for (int c = 0; c < _cols; ++c) {
            const int i = r * _cols + c;
            if (c + 1 < _cols) add_link(i, i + 1, 1.0f);
            if (r + 1 < _rows) add_link(i, i + _cols, 1.0f);
            if (c + 1 < _cols && r + 1 < _rows) {
                add_link(i, i + _cols + 1, 0.7f);
                add_link(i + 1, i + _cols, 0.7f);
            }
        }
    }
}

void VerletClothSim::set_pin(int col, int row, bool pinned) {
    if (col < 0 || col >= _cols || row < 0 || row >= _rows) return;
    _pinned[static_cast<std::size_t>(row * _cols + col)] = pinned ? 1u : 0u;
}

void VerletClothSim::set_pin_position(int col, int row, ClothVec3 pos) {
    if (col < 0 || col >= _cols || row < 0 || row >= _rows) return;
    const std::size_t idx = static_cast<std::size_t>(row * _cols + col);
    _pos[idx] = pos;
    _prev_pos[idx] = pos;
}

void VerletClothSim::set_sphere_collider(const SphereCollider& collider) {
    _colliders.clear();
    _colliders.push_back(collider);
}

void VerletClothSim::step(float dt_sec, ClothVec3 wind_vel, float gravity_y, int solver_iterations) {
    if (_pos.empty() || dt_sec <= 1e-6f) return;

    const float dt = std::min(dt_sec, 0.033f);
    const float dt_sq = dt * dt;
    const float damping = 0.96f;

    for (std::size_t i = 0; i < _pos.size(); ++i) {
        if (_pinned[i]) continue;
        const ClothVec3 vel = (_pos[i] - _prev_pos[i]) * damping;
        _prev_pos[i] = _pos[i];

        const ClothVec3 accel{
            wind_vel.x * 2.2f,
            gravity_y + wind_vel.y * 1.4f,
            wind_vel.z * 2.2f
        };
        _pos[i] = _pos[i] + vel + accel * dt_sq;
    }

    const int iters = std::max(1, solver_iterations);
    for (int iter = 0; iter < iters; ++iter) {
        for (const auto& c : _constraints) {
            const ClothVec3 delta = _pos[c.b] - _pos[c.a];
            const float dist = std::sqrt(delta.x * delta.x + delta.y * delta.y + delta.z * delta.z);
            if (dist <= 1e-5f) continue;

            const float diff = ((dist - c.rest_length) / dist) * c.stiffness;
            const bool pin_a = _pinned[c.a] != 0u;
            const bool pin_b = _pinned[c.b] != 0u;
            if (pin_a && pin_b) continue;

            if (pin_a) {
                _pos[c.b] = _pos[c.b] - delta * diff;
            } else if (pin_b) {
                _pos[c.a] = _pos[c.a] + delta * diff;
            } else {
                const ClothVec3 half = delta * (diff * 0.5f);
                _pos[c.a] = _pos[c.a] + half;
                _pos[c.b] = _pos[c.b] - half;
            }
        }

        for (const auto& col : _colliders) {
            for (std::size_t i = 0; i < _pos.size(); ++i) {
                if (_pinned[i]) continue;
                const ClothVec3 d = _pos[i] - col.center;
                const float dist_sq = d.x * d.x + d.y * d.y + d.z * d.z;
                if (dist_sq < col.radius * col.radius && dist_sq > 1e-8f) {
                    const float dist = std::sqrt(dist_sq);
                    _pos[i] = col.center + d * (col.radius / dist);
                }
            }
        }
    }
}

} // namespace droj::core::physics
