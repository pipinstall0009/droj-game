#include "droj/core/acoustic_ray_occlusion.hpp"

#include <algorithm>
#include <cmath>

namespace droj::core::audio {

namespace {
constexpr float kGoldenAngle = 2.39996322972865332f;

inline float clampf(float v, float lo, float hi) noexcept {
    return std::clamp(v, lo, hi);
}
} // namespace

void AcousticRayEstimator::set_obstacles(std::vector<AcousticObstacleBox> obstacles) {
    obstacles_ = std::move(obstacles);
}

void AcousticRayEstimator::clear_obstacles() noexcept {
    obstacles_.clear();
}

std::array<float, 3> AcousticRayEstimator::fibonacci_sphere_dir(std::size_t idx) noexcept {
    const float y = 1.0f - (static_cast<float>(idx) / static_cast<float>(kSphereRays - 1u)) * 2.0f;
    const float r = std::sqrt(std::max(0.0f, 1.0f - y * y));
    const float theta = kGoldenAngle * static_cast<float>(idx);
    return {std::cos(theta) * r, y, std::sin(theta) * r};
}

bool AcousticRayEstimator::ray_intersects_aabb(
    float ox, float oy, float oz,
    float dx, float dy, float dz,
    float max_t,
    const AcousticObstacleBox& box,
    float& out_t) noexcept {
    float tmin = 0.0f;
    float tmax = max_t;

    const float origins[3] = {ox, oy, oz};
    const float dirs[3] = {dx, dy, dz};
    const float bmin[3] = {box.min_x, box.min_y, box.min_z};
    const float bmax[3] = {box.max_x, box.max_y, box.max_z};

    for (int axis = 0; axis < 3; ++axis) {
        if (std::abs(dirs[axis]) < 1e-6f) {
            if (origins[axis] < bmin[axis] || origins[axis] > bmax[axis]) {
                return false;
            }
        } else {
            const float inv_d = 1.0f / dirs[axis];
            float t1 = (bmin[axis] - origins[axis]) * inv_d;
            float t2 = (bmax[axis] - origins[axis]) * inv_d;
            if (t1 > t2) {
                std::swap(t1, t2);
            }
            tmin = std::max(tmin, t1);
            tmax = std::min(tmax, t2);
            if (tmin > tmax) {
                return false;
            }
        }
    }

    out_t = tmin;
    return tmin >= 0.0f && tmin <= max_t;
}

float AcousticRayEstimator::compute_sabine_rt60(
    float room_volume_m3,
    float surface_area_m2,
    float avg_absorption) noexcept {
    const float abs_clamped = clampf(avg_absorption, 0.02f, 0.99f);
    const float equiv_area = std::max(0.5f, surface_area_m2 * abs_clamped);
    return clampf((0.161f * std::max(1.0f, room_volume_m3)) / equiv_area, 0.08f, 6.0f);
}

float AcousticRayEstimator::compute_cold_air_hf_loss_db(
    float distance_m,
    float ambient_temp_c,
    float humidity_01) noexcept {
    // Sub-zero dry air absorbs high frequencies more strongly per meter
    const float cold_scale = 1.0f + clampf((-ambient_temp_c) / 35.0f, 0.0f, 1.2f);
    const float dry_scale = 1.0f + (1.0f - clampf(humidity_01, 0.0f, 1.0f)) * 0.45f;
    return clampf(std::max(0.0f, distance_m) * 0.085f * cold_scale * dry_scale, 0.0f, 24.0f);
}

AcousticSampleResult AcousticRayEstimator::evaluate_source_to_listener(
    float src_x, float src_y, float src_z,
    float dst_x, float dst_y, float dst_z,
    float ambient_temp_c,
    float humidity_01) const noexcept {
    AcousticSampleResult res;

    const float vx = dst_x - src_x;
    const float vy = dst_y - src_y;
    const float vz = dst_z - src_z;
    const float dist = std::sqrt(vx * vx + vy * vy + vz * vz);
    res.air_hf_atten_db = compute_cold_air_hf_loss_db(dist, ambient_temp_c, humidity_01);

    float total_loss_db = 0.0f;
    if (dist > 0.001f) {
        const float dx = vx / dist;
        const float dy = vy / dist;
        const float dz = vz / dist;
        for (const auto& box : obstacles_) {
            float hit_t = 0.0f;
            if (ray_intersects_aabb(src_x, src_y, src_z, dx, dy, dz, dist, box, hit_t)) {
                total_loss_db += box.transmission_loss_db;
            }
        }
    }

    res.direct_occlusion_01 = clampf(total_loss_db / 28.0f, 0.0f, 1.0f);

    // 16-ray early-reflection enclosure probe from listener position
    std::uint32_t hits = 0u;
    float sum_hit_dist = 0.0f;
    float sum_abs = 0.0f;
    for (std::size_t i = 0; i < kSphereRays; ++i) {
        const auto dir = fibonacci_sphere_dir(i);
        float best_t = 24.0f;
        float hit_abs = 0.35f;
        bool hit_any = false;
        for (const auto& box : obstacles_) {
            float t = 0.0f;
            if (ray_intersects_aabb(dst_x, dst_y, dst_z, dir[0], dir[1], dir[2], best_t, box, t)) {
                best_t = t;
                hit_abs = box.absorption_coeff;
                hit_any = true;
            }
        }
        if (hit_any) {
            ++hits;
            sum_hit_dist += best_t;
            sum_abs += hit_abs;
        }
    }

    const float enclosure = static_cast<float>(hits) / static_cast<float>(kSphereRays);
    const float avg_radius = (hits > 0u) ? (sum_hit_dist / static_cast<float>(hits)) : 18.0f;
    const float avg_abs = (hits > 0u) ? (sum_abs / static_cast<float>(hits)) : 0.85f;
    const float est_vol = 4.18879f * avg_radius * avg_radius * avg_radius;
    const float est_area = 12.56637f * avg_radius * avg_radius;

    res.estimated_rt60_sec = compute_sabine_rt60(est_vol, est_area, avg_abs) * (0.35f + 0.65f * enclosure);
    res.wet_reverb_gain = clampf(0.08f + enclosure * (1.0f - avg_abs) * 0.58f, 0.05f, 0.72f);

    const float air_cutoff = 19500.0f - res.air_hf_atten_db * 420.0f;
    const float occ_cutoff = 19500.0f * (1.0f - res.direct_occlusion_01 * 0.92f);
    res.lowpass_cutoff_hz = clampf(std::min(air_cutoff, occ_cutoff), 480.0f, 20000.0f);

    return res;
}

} // namespace droj::core::audio
