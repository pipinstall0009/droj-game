#pragma once

#include <array>
#include <cstdint>
#include <vector>

namespace droj::core::audio {

enum class FoleyEventType : std::uint8_t {
    SnowFootstep = 0,
    StoneFootstep = 1,
    ParryClang = 2,
    BladeSlash = 3,
    BowTwang = 4,
    WolfGrowl = 5,
    FrostShatter = 6,
    UiRuneChime = 7
};

struct FoleyVoice {
    bool active{false};
    FoleyEventType type{FoleyEventType::SnowFootstep};
    float age_sec{0.0f};
    float duration_sec{0.35f};
    float gain{0.7f};
    float pan{0.0f};           // [-1.0, +1.0]
    float base_freq_hz{220.0f};
    float phase_a{0.0f};
    float phase_b{0.0f};
    float phase_c{0.0f};
    float lp_state{0.0f};
    float bp_state_1{0.0f};
    float bp_state_2{0.0f};
    std::uint32_t rng_state{0x12345678u};
    std::array<float, 256> ks_buffer{};
    std::uint32_t ks_write_idx{0u};
    std::uint32_t ks_delay_len{64u};
};

class FoleyModalSynthesizer {
public:
    static constexpr std::size_t kMaxVoices = 16u;

    explicit FoleyModalSynthesizer(float sample_rate_hz = 44100.0f);

    void set_sample_rate(float sample_rate_hz) noexcept;
    void trigger_event(
        FoleyEventType type,
        float intensity = 1.0f,
        float pan = 0.0f,
        float pitch_scale = 1.0f,
        std::uint32_t seed = 0x9E3779B9u) noexcept;

    void render_stereo(float* out_left, float* out_right, std::uint32_t frame_count) noexcept;
    void clear_all_voices() noexcept;

    [[nodiscard]] std::uint32_t active_voice_count() const noexcept;
    [[nodiscard]] float last_rms_level() const noexcept { return last_rms_level_; }
    [[nodiscard]] float sample_rate() const noexcept { return sample_rate_hz_; }

private:
    float sample_rate_hz_{44100.0f};
    std::array<FoleyVoice, kMaxVoices> voices_{};
    float last_rms_level_{0.0f};

    [[nodiscard]] static float next_white_noise(std::uint32_t& state) noexcept;
    [[nodiscard]] float sample_voice(FoleyVoice& v, float dt) noexcept;
    [[nodiscard]] std::size_t allocate_voice_slot() noexcept;
};

} // namespace droj::core::audio
