#include "droj/core/audio_dsp_engine.hpp"

#include <algorithm>
#include <cmath>

namespace droj::core::audio {

namespace {
constexpr float PI_F = 3.14159265358979323846f;
constexpr float TWO_PI_F = 6.28318530717958647692f;
} // namespace

void BiquadFilter::configure(Mode mode, float sample_rate_hz, float cutoff_hz, float q_factor) noexcept {
    const float sr = std::max(8000.0f, sample_rate_hz);
    const float fc = std::clamp(cutoff_hz, 20.0f, sr * 0.45f);
    const float q = std::max(0.1f, q_factor);

    const float w0 = TWO_PI_F * (fc / sr);
    const float cos_w0 = std::cos(w0);
    const float sin_w0 = std::sin(w0);
    const float alpha = sin_w0 / (2.0f * q);

    float b0 = 0.0f, b1 = 0.0f, b2 = 0.0f;
    float a0 = 1.0f + alpha;
    float a1 = -2.0f * cos_w0;
    float a2 = 1.0f - alpha;

    switch (mode) {
        case Mode::LowPass:
            b0 = (1.0f - cos_w0) * 0.5f;
            b1 = 1.0f - cos_w0;
            b2 = b0;
            break;
        case Mode::BandPass:
            b0 = alpha;
            b1 = 0.0f;
            b2 = -alpha;
            break;
        case Mode::HighPass:
            b0 = (1.0f + cos_w0) * 0.5f;
            b1 = -(1.0f + cos_w0);
            b2 = b0;
            break;
    }

    _b0 = b0 / a0;
    _b1 = b1 / a0;
    _b2 = b2 / a0;
    _a1 = a1 / a0;
    _a2 = a2 / a0;
}

float BiquadFilter::process(float input) noexcept {
    const float out = _b0 * input + _z1;
    _z1 = _b1 * input - _a1 * out + _z2;
    _z2 = _b2 * input - _a2 * out;
    return out;
}

void BiquadFilter::reset() noexcept {
    _z1 = 0.0f;
    _z2 = 0.0f;
}

CombFilter::CombFilter(std::size_t delay_samples)
    : _buffer(std::max<std::size_t>(64u, delay_samples), 0.0f) {}

void CombFilter::set_params(float feedback, float damp) noexcept {
    _feedback = std::clamp(feedback, 0.0f, 0.96f);
    _damp = std::clamp(damp, 0.0f, 0.95f);
}

float CombFilter::process(float input) noexcept {
    const float output = _buffer[_idx];
    _filter_store = (output * (1.0f - _damp)) + (_filter_store * _damp);
    _buffer[_idx] = input + (_filter_store * _feedback);
    _idx = (_idx + 1u) % _buffer.size();
    return output;
}

void CombFilter::clear() noexcept {
    std::fill(_buffer.begin(), _buffer.end(), 0.0f);
    _filter_store = 0.0f;
    _idx = 0;
}

WinterAudioDspEngine::WinterAudioDspEngine(float sample_rate_hz)
    : _sample_rate(std::max(8000.0f, sample_rate_hz)),
      _comb_left{CombFilter(1116), CombFilter(1188), CombFilter(1277), CombFilter(1356)},
      _comb_right{CombFilter(1139), CombFilter(1211), CombFilter(1300), CombFilter(1379)} {
    _wind_bandpass.configure(BiquadFilter::Mode::BandPass, _sample_rate, 420.0f, 1.4f);
    _crackle_highpass.configure(BiquadFilter::Mode::HighPass, _sample_rate, 2400.0f, 0.8f);
    for (std::size_t i = 0; i < 4; ++i) {
        _comb_left[i].set_params(0.74f, 0.35f);
        _comb_right[i].set_params(0.74f, 0.35f);
    }
}

void WinterAudioDspEngine::set_environment(float wind_intensity, float campfire_proximity, float cavern_reverb_mix) noexcept {
    _wind_intensity = std::clamp(wind_intensity, 0.0f, 1.0f);
    _campfire_proximity = std::clamp(campfire_proximity, 0.0f, 1.0f);
    _reverb_mix = std::clamp(cavern_reverb_mix, 0.0f, 0.85f);

    const float cutoff = 260.0f + _wind_intensity * 680.0f;
    _wind_bandpass.configure(BiquadFilter::Mode::BandPass, _sample_rate, cutoff, 1.2f + _wind_intensity * 1.4f);
}

void WinterAudioDspEngine::trigger_impact_transient(float strength, float pitch_hz) noexcept {
    _impact_env = std::max(_impact_env, std::clamp(strength, 0.1f, 1.5f));
    _impact_freq = std::clamp(pitch_hz, 40.0f, 600.0f);
    _impact_phase = 0.0f;
}

float WinterAudioDspEngine::next_white_noise() noexcept {
    std::uint64_t x = _rng_state;
    x ^= x >> 12;
    x ^= x << 25;
    x ^= x >> 27;
    _rng_state = x;
    const std::uint32_t hi = static_cast<std::uint32_t>((x * 0x2545F4914F6CDD1DULL) >> 32u);
    return (static_cast<float>(hi & 0xFFFFu) / 32767.5f) - 1.0f;
}

float WinterAudioDspEngine::soft_clip(float x) noexcept {
    return x / (1.0f + std::abs(x));
}

void WinterAudioDspEngine::synthesize_stereo_block(float* out_left, float* out_right, std::size_t frame_count) {
    if (!out_left || !out_right || frame_count == 0) return;

    const float dt = 1.0f / _sample_rate;
    const float impact_decay = std::exp(-18.0f * dt);
    const float crackle_decay = std::exp(-95.0f * dt);
    _last_peak = 0.0f;

    for (std::size_t i = 0; i < frame_count; ++i) {
        const float n_raw = next_white_noise();
        const float wind = _wind_bandpass.process(n_raw) * (0.25f + _wind_intensity * 0.75f);

        // Искровой треск костра
        if (_campfire_proximity > 0.05f && std::abs(n_raw) > 0.9965f) {
            _crackle_env = std::min(1.0f, _crackle_env + 0.85f * _campfire_proximity);
        }
        const float crackle = _crackle_highpass.process(n_raw) * _crackle_env * 0.45f;
        _crackle_env *= crackle_decay;

        // Ударный субобертон
        float impact = 0.0f;
        if (_impact_env > 0.001f) {
            _impact_phase += TWO_PI_F * (_impact_freq * (0.6f + 0.4f * _impact_env)) * dt;
            if (_impact_phase > TWO_PI_F) _impact_phase -= TWO_PI_F;
            impact = std::sin(_impact_phase) * _impact_env * 0.65f;
            _impact_env *= impact_decay;
        }

        const float dry_l = wind * 0.95f + crackle * 0.85f + impact;
        const float dry_r = wind * 1.05f + crackle * 1.15f + impact;

        float wet_l = 0.0f;
        float wet_r = 0.0f;
        for (std::size_t c = 0; c < 4; ++c) {
            wet_l += _comb_left[c].process(dry_l);
            wet_r += _comb_right[c].process(dry_r);
        }
        wet_l *= 0.25f;
        wet_r *= 0.25f;

        const float mix_l = soft_clip(dry_l * (1.0f - _reverb_mix) + wet_l * _reverb_mix);
        const float mix_r = soft_clip(dry_r * (1.0f - _reverb_mix) + wet_r * _reverb_mix);

        out_left[i] = mix_l;
        out_right[i] = mix_r;
        _last_peak = std::max(_last_peak, std::max(std::abs(mix_l), std::abs(mix_r)));
    }
}

} // namespace droj::core::audio
