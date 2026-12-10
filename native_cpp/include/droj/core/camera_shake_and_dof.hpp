#pragma once

#include <cstdint>

namespace droj::core::visual {

struct CameraFxState {
    float offset_x{0.0f};
    float offset_y{0.0f};
    float offset_z{0.0f};
    float rot_pitch_deg{0.0f};
    float rot_yaw_deg{0.0f};
    float rot_roll_deg{0.0f};
    float fov_offset_deg{0.0f};
    float focus_distance_m{12.0f};
    float trauma_01{0.0f};
};

class CameraShakeAndDofSolver {
public:
    CameraShakeAndDofSolver() = default;

    void add_trauma(float amount_01) noexcept;
    void trigger_fov_kick(float delta_deg) noexcept;
    void set_target_focus_distance(float dist_m) noexcept;
    void step(float dt) noexcept;
    void reset() noexcept;

    [[nodiscard]] const CameraFxState& state() const noexcept { return state_; }

private:
    CameraFxState state_{};
    float elapsed_sec_{0.0f};
    float fov_velocity_{0.0f};
    float target_focus_m_{12.0f};

    [[nodiscard]] static float pseudo_noise_1d(float x) noexcept;
};

} // namespace droj::core::visual
