#pragma once

#include <array>
#include <cstdint>
#include <vector>

namespace droj::core::audio {

struct AcousticObstacleBox {
    float min_x{0.0f}, min_y{0.0f}, min_z{0.0f};
    float max_x{0.0f}, max_y{0.0f}, max_z{0.0f};
    float absorption_coeff{0.35f}; // 0.05 ice/stone, 0.65 timber/fur
    float transmission_loss_db{12.0f};
};

struct AcousticSampleResult {
    float direct_occlusion_01{0.0f};
    float lowpass_cutoff_hz{18500.0f};
    float wet_reverb_gain{0.12f};
    float estimated_rt60_sec{0.45f};
    float air_hf_atten_db{0.0f};
};

class AcousticRayEstimator {
public:
    static constexpr std::size_t kSphereRays = 16u;

    void set_obstacles(std::vector<AcousticObstacleBox> obstacles);
    void clear_obstacles() noexcept;

    [[nodiscard]] AcousticSampleResult evaluate_source_to_listener(
        float src_x, float src_y, float src_z,
        float dst_x, float dst_y, float dst_z,
        float ambient_temp_c = -12.0f,
        float humidity_01 = 0.65f) const noexcept;

    [[nodiscard]] static float compute_sabine_rt60(
        float room_volume_m3,
        float surface_area_m2,
        float avg_absorption) noexcept;

    [[nodiscard]] static float compute_cold_air_hf_loss_db(
        float distance_m,
        float ambient_temp_c,
        float humidity_01) noexcept;

private:
    std::vector<AcousticObstacleBox> obstacles_;

    [[nodiscard]] static bool ray_intersects_aabb(
        float ox, float oy, float oz,
        float dx, float dy, float dz,
        float max_t,
        const AcousticObstacleBox& box,
        float& out_t) noexcept;

    [[nodiscard]] static std::array<float, 3> fibonacci_sphere_dir(std::size_t idx) noexcept;
};

} // namespace droj::core::audio
