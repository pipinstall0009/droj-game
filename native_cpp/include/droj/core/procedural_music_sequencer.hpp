#pragma once

#include <array>
#include <cstdint>

namespace droj::core::audio {

enum class NordicScaleMode : std::uint8_t {
    DDorian = 0,
    AAeolian = 1,
    EPhrygianDominant = 2
};

struct SequencerContext {
    float bpm{76.0f};
    float combat_tension{0.0f};
    float blizzard_intensity{0.2f};
    NordicScaleMode scale{NordicScaleMode::DDorian};
};

class NordicMusicSynthesizer {
public:
    explicit NordicMusicSynthesizer(float sample_rate_hz = 44100.0f);

    void set_context(const SequencerContext& ctx) noexcept;
    void render_stereo_block(float* out_left, float* out_right, std::uint32_t frame_count) noexcept;
    void reset() noexcept;

    [[nodiscard]] std::uint32_t current_step() const noexcept { return step_index_; }
    [[nodiscard]] float last_peak_level() const noexcept { return last_peak_; }

private:
    float sample_rate_hz_{44100.0f};
    SequencerContext ctx_{};
    double step_timer_sec_{0.0};
    std::uint32_t step_index_{0u};

    float drone_phase_{0.0f};
    float drone_sub_phase_{0.0f};
    float tagel_phase_{0.0f};
    float tagel_env_{0.0f};
    float tagel_freq_hz_{146.83f};
    float drum_phase_{0.0f};
    float drum_env_{0.0f};
    float chime_phase_{0.0f};
    float chime_env_{0.0f};
    float chime_freq_hz_{587.33f};
    float last_peak_{0.0f};

    void advance_step() noexcept;
    [[nodiscard]] static float midi_to_hz(int midi_note) noexcept;
    [[nodiscard]] static int scale_degree_to_midi(NordicScaleMode mode, int degree, int octave_offset) noexcept;
};

} // namespace droj::core::audio
