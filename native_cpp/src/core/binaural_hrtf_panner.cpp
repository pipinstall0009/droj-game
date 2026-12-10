#include "droj/core/binaural_hrtf_panner.hpp"

#include <algorithm>
#include <cmath>

namespace droj::core::audio {

namespace {
constexpr float kSpeedOfSoundColdMs = 324.0f; // Speed of sound at -12C

inline float clampf(float v, float lo, float hi) noexcept {
    return std::clamp(v, lo, hi);
}
} // namespace

BinauralHrtfPanner::BinauralHrtfPanner(float sample_rate_hz)
    : sample_rate_hz_(std::max(8000.0f, sample_rate_hz)) {
    reset();
}

void BinauralHrtfPanner::reset() noexcept {
    delay_l_.fill(0.0f);
    delay_r_.fill(0.0f);
    write_idx_ = 0u;
    lp_l_ = 0.0f;
    lp_r_ = 0.0f;
}

BinauralParams BinauralHrtfPanner::compute_binaural_params(
    float azimuth_rad,
    float distance_m,
    float head_radius_m) const noexcept {
    BinauralParams p;
    const float sin_az = std::sin(azimuth_rad);
    const float abs_az = std::abs(azimuth_rad);
    const float r = std::max(0.05f, head_radius_m);

    // Woodworth spherical head ITD formula: (r / c) * (sin(theta) + theta)
    const float itd_sec = (r / kSpeedOfSoundColdMs) * (std::abs(sin_az) + std::min(1.5707963f, abs_az));
    const float itd_samples = clampf(itd_sec * sample_rate_hz_, 0.0f, static_cast<float>(kDelayLineSize - 4u));

    const float dist_atten = 1.0f / (1.0f + std::max(0.0f, distance_m) * 0.14f);
    const float ild_bias = std::abs(sin_az) * 0.42f;

    if (sin_az >= 0.0f) {
        // Sound on the right
        p.left_delay_samples = itd_samples;
        p.right_delay_samples = 0.0f;
        p.left_gain = dist_atten * (1.0f - ild_bias);
        p.right_gain = dist_atten;
        p.left_head_shadow_hz = clampf(18500.0f - std::abs(sin_az) * 12500.0f, 3200.0f, 18500.0f);
        p.right_head_shadow_hz = 18500.0f;
    } else {
        // Sound on the left
        p.left_delay_samples = 0.0f;
        p.right_delay_samples = itd_samples;
        p.left_gain = dist_atten;
        p.right_gain = dist_atten * (1.0f - ild_bias);
        p.left_head_shadow_hz = 18500.0f;
        p.right_head_shadow_hz = clampf(18500.0f - std::abs(sin_az) * 12500.0f, 3200.0f, 18500.0f);
    }

    return p;
}

void BinauralHrtfPanner::process_mono_to_stereo(
    const float* in_mono,
    float* out_left,
    float* out_right,
    std::uint32_t frame_count,
    float azimuth_rad,
    float distance_m) noexcept {
    if (!in_mono || !out_left || !out_right || frame_count == 0u) {
        return;
    }

    const BinauralParams bp = compute_binaural_params(azimuth_rad, distance_m);
    const float alpha_l = clampf(1.0f - std::exp(-6.2831853f * bp.left_head_shadow_hz / sample_rate_hz_), 0.05f, 0.99f);
    const float alpha_r = clampf(1.0f - std::exp(-6.2831853f * bp.right_head_shadow_hz / sample_rate_hz_), 0.05f, 0.99f);

    const std::size_t d_l = static_cast<std::size_t>(bp.left_delay_samples);
    const std::size_t d_r = static_cast<std::size_t>(bp.right_delay_samples);

    for (std::uint32_t i = 0; i < frame_count; ++i) {
        const float x = in_mono[i];
        delay_l_[write_idx_] = x;
        delay_r_[write_idx_] = x;

        const std::size_t read_l = (write_idx_ + kDelayLineSize - d_l) % kDelayLineSize;
        const std::size_t read_r = (write_idx_ + kDelayLineSize - d_r) % kDelayLineSize;

        lp_l_ += alpha_l * (delay_l_[read_l] - lp_l_);
        lp_r_ += alpha_r * (delay_r_[read_r] - lp_r_);

        out_left[i] = lp_l_ * bp.left_gain;
        out_right[i] = lp_r_ * bp.right_gain;

        write_idx_ = (write_idx_ + 1u) % kDelayLineSize;
    }
}

} // namespace droj::core::audio
