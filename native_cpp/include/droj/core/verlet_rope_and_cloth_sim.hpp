#pragma once

#include <cstdint>
#include <vector>

namespace droj::core::physics {

struct ClothVec3 {
    float x{0.0f}, y{0.0f}, z{0.0f};

    ClothVec3 operator+(const ClothVec3& o) const noexcept { return {x + o.x, y + o.y, z + o.z}; }
    ClothVec3 operator-(const ClothVec3& o) const noexcept { return {x - o.x, y - o.y, z - o.z}; }
    ClothVec3 operator*(float s) const noexcept { return {x * s, y * s, z * s}; }
};

struct DistanceConstraint {
    std::uint32_t a{0};
    std::uint32_t b{0};
    float rest_length{0.1f};
    float stiffness{1.0f};
};

struct SphereCollider {
    ClothVec3 center;
    float radius{0.4f};
};

/// Высокоскоростной C++20 солвер Верле для ткани (плащи, знамёна) и канатов с коллизиями.
class VerletClothSim {
public:
    void build_grid(int cols, int rows, float spacing_x, float spacing_y, float top_width = 0.7f, float bottom_width = 1.15f);
    void set_pin(int col, int row, bool pinned);
    void set_pin_position(int col, int row, ClothVec3 pos);
    void set_sphere_collider(const SphereCollider& collider);

    void step(float dt_sec, ClothVec3 wind_vel, float gravity_y = -9.8f, int solver_iterations = 5);

    [[nodiscard]] const std::vector<ClothVec3>& positions() const noexcept { return _pos; }
    [[nodiscard]] std::size_t vertex_count() const noexcept { return _pos.size(); }
    [[nodiscard]] std::size_t constraint_count() const noexcept { return _constraints.size(); }

private:
    int _cols{0};
    int _rows{0};
    std::vector<ClothVec3> _pos;
    std::vector<ClothVec3> _prev_pos;
    std::vector<std::uint8_t> _pinned;
    std::vector<DistanceConstraint> _constraints;
    std::vector<SphereCollider> _colliders;
};

} // namespace droj::core::physics
