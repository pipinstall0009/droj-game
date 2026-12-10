#pragma once

#include <array>
#include <cstdint>
#include <vector>

namespace droj::core::animation {

struct Vec3a {
    float x{0.0f};
    float y{0.0f};
    float z{0.0f};
};

struct TwoBoneIkOutput {
    Vec3a mid_joint{};
    Vec3a end_effector{};
    bool reached{false};
};

class ProceduralCombatIkSolver {
public:
    ProceduralCombatIkSolver() = default;

    [[nodiscard]] static TwoBoneIkOutput solve_two_bone_analytic(
        const Vec3a& root,
        const Vec3a& target,
        const Vec3a& pole_target,
        float upper_len,
        float lower_len) noexcept;

    static void solve_fabrik_chain(
        std::vector<Vec3a>& io_joints,
        const Vec3a& target,
        std::uint32_t iterations = 6u,
        float tolerance = 0.002f) noexcept;

    void add_hit_recoil_impulse(const Vec3a& impulse) noexcept;
    void step_recoil_spring(float dt) noexcept;
    [[nodiscard]] Vec3a recoil_offset() const noexcept { return recoil_pos_; }

private:
    Vec3a recoil_pos_{};
    Vec3a recoil_vel_{};
};

} // namespace droj::core::animation
