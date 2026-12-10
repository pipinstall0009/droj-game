#pragma once

#include <array>
#include <cstdint>
#include <vector>

namespace droj::core::audio {

/// Биквадратный БИХ-фильтр (LowPass / BandPass / HighPass) для процедурного звука метели и шагов.
class BiquadFilter {
public:
    enum class Mode : std::uint8_t {
        LowPass = 0,
        BandPass = 1,
        HighPass = 2,
    };

    void configure(Mode mode, float sample_rate_hz, float cutoff_hz, float q_factor = 0.707f) noexcept;
    [[nodiscard]] float process(float input) noexcept;
    void reset() noexcept;

private:
    float _b0{1.0f}, _b1{0.0f}, _b2{0.0f};
    float _a1{0.0f}, _a2{0.0f};
    float _z1{0.0f}, _z2{0.0f};
};

/// Гребенчатый фильтр с демпфированием для реверберации пещер и ущелий (Schroeder / Freeverb).
class CombFilter {
public:
    explicit CombFilter(std::size_t delay_samples = 1024u);
    void set_params(float feedback, float damp) noexcept;
    [[nodiscard]] float process(float input) noexcept;
    void clear() noexcept;

private:
    std::vector<float> _buffer;
    std::size_t _idx{0};
    float _feedback{0.72f};
    float _damp{0.35f};
    float _filter_store{0.0f};
};

/// Процедурный DSP-синтезатор зимнего амбиента (ветер метели, треск костра, ледяные удары) и ревербератор.
class WinterAudioDspEngine {
public:
    explicit WinterAudioDspEngine(float sample_rate_hz = 44100.0f);

    void set_environment(float wind_intensity, float campfire_proximity, float cavern_reverb_mix) noexcept;
    void trigger_impact_transient(float strength, float pitch_hz = 110.0f) noexcept;

    void synthesize_stereo_block(float* out_left, float* out_right, std::size_t frame_count);

    [[nodiscard]] float sample_rate() const noexcept { return _sample_rate; }
    [[nodiscard]] float last_peak_amplitude() const noexcept { return _last_peak; }

private:
    float next_white_noise() noexcept;
    static float soft_clip(float x) noexcept;

    float _sample_rate{44100.0f};
    std::uint64_t _rng_state{0x9E3779B97F4A7C15ULL};

    float _wind_intensity{0.4f};
    float _campfire_proximity{0.0f};
    float _reverb_mix{0.25f};

    float _impact_env{0.0f};
    float _impact_phase{0.0f};
    float _impact_freq{110.0f};
    float _crackle_env{0.0f};
    float _last_peak{0.0f};

    BiquadFilter _wind_bandpass;
    BiquadFilter _crackle_highpass;
    std::array<CombFilter, 4> _comb_left;
    std::array<CombFilter, 4> _comb_right;
};

} // namespace droj::core::audio
