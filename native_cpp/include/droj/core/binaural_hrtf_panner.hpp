#pragma once

#include <array>
#include <cstdint>

namespace droj::core::audio {

struct BinauralParams {
    float left_gain{1.0f};
    float right_gain{1.0f};
    float left_delay_samples{0.0f};
    float right_delay_samples{0.0f};
    float left_head_shadow_hz{18500.0f};
    float right_head_shadow_hz{18500.0f};
};

class BinauralHrtfPanner {
public:
    static constexpr std::size_t kDelayLineSize = 128u;

    explicit BinauralHrtfPanner(float sample_rate_hz = 44100.0f);

    [[nodiscard]] BinauralParams compute_binaural_params(
        float azimuth_rad,
        float distance_m,
        float head_radius_m = 0.0875f) const noexcept;

    void process_mono_to_stereo(
        const float* in_mono,
        float* out_left,
        float* out_right,
        std::uint32_t frame_count,
        float azimuth_rad,
        float distance_m) noexcept;

    void reset() noexcept;

private:
    float sample_rate_hz_{44100.0f};
    std::array<float, kDelayLineSize> delay_l_{};
    std::array<float, kDelayLineSize> delay_r_{};
    std::size_t write_idx_{0u};
    float lp_l_{0.0f};
    float lp_r_{0.0f};
};

} // namespace droj::core::audio
