#include "droj/core/audio_foley_synth.hpp"

#include <algorithm>
#include <cmath>

namespace droj::core::audio {

namespace {
constexpr float kTwoPi = 6.28318530717958647692f;

inline float clampf(float v, float lo, float hi) noexcept {
    return std::clamp(v, lo, hi);
}
} // namespace

FoleyModalSynthesizer::FoleyModalSynthesizer(float sample_rate_hz) {
    set_sample_rate(sample_rate_hz);
}

void FoleyModalSynthesizer::set_sample_rate(float sample_rate_hz) noexcept {
    sample_rate_hz_ = std::max(8000.0f, sample_rate_hz);
}

float FoleyModalSynthesizer::next_white_noise(std::uint32_t& state) noexcept {
    // Xorshift32
    state ^= state << 13u;
    state ^= state >> 17u;
    state ^= state << 5u;
    const float u = static_cast<float>(state & 0x00FFFFFFu) / static_cast<float>(0x01000000u);
    return u * 2.0f - 1.0f;
}

std::size_t FoleyModalSynthesizer::allocate_voice_slot() noexcept {
    std::size_t oldest_idx = 0u;
    float max_age = -1.0f;
    for (std::size_t i = 0; i < kMaxVoices; ++i) {
        if (!voices_[i].active) {
            return i;
        }
        if (voices_[i].age_sec > max_age) {
            max_age = voices_[i].age_sec;
            oldest_idx = i;
        }
    }
    return oldest_idx;
}

void FoleyModalSynthesizer::trigger_event(
    FoleyEventType type,
    float intensity,
    float pan,
    float pitch_scale,
    std::uint32_t seed) noexcept {
    const std::size_t idx = allocate_voice_slot();
    FoleyVoice& v = voices_[idx];
    v = FoleyVoice{};
    v.active = true;
    v.type = type;
    v.gain = clampf(intensity, 0.05f, 1.5f);
    v.pan = clampf(pan, -1.0f, 1.0f);
    v.rng_state = (seed == 0u) ? 0x13579BDFu : seed;

    const float p = clampf(pitch_scale, 0.5f, 2.0f);
    switch (type) {
        case FoleyEventType::SnowFootstep:
            v.duration_sec = 0.24f;
            v.base_freq_hz = 1150.0f * p;
            break;
        case FoleyEventType::StoneFootstep:
            v.duration_sec = 0.14f;
            v.base_freq_hz = 290.0f * p;
            break;
        case FoleyEventType::ParryClang:
            v.duration_sec = 0.72f;
            v.base_freq_hz = 740.0f * p;
            break;
        case FoleyEventType::BladeSlash:
            v.duration_sec = 0.22f;
            v.base_freq_hz = 520.0f * p;
            break;
        case FoleyEventType::BowTwang: {
            v.duration_sec = 0.55f;
            v.base_freq_hz = 196.0f * p;
            const std::uint32_t delay = static_cast<std::uint32_t>(
                clampf(sample_rate_hz_ / std::max(80.0f, v.base_freq_hz), 16.0f, 255.0f));
            v.ks_delay_len = delay;
            for (std::uint32_t i = 0; i < delay; ++i) {
                v.ks_buffer[i] = next_white_noise(v.rng_state) * 0.85f;
            }
            break;
        }
        case FoleyEventType::WolfGrowl:
            v.duration_sec = 0.65f;
            v.base_freq_hz = 92.0f * p;
            break;
        case FoleyEventType::FrostShatter:
            v.duration_sec = 0.42f;
            v.base_freq_hz = 2400.0f * p;
            break;
        case FoleyEventType::UiRuneChime:
            v.duration_sec = 0.48f;
            v.base_freq_hz = 528.0f * p;
            break;
    }
}

float FoleyModalSynthesizer::sample_voice(FoleyVoice& v, float dt) noexcept {
    if (v.age_sec >= v.duration_sec) {
        v.active = false;
        return 0.0f;
    }

    const float t_norm = clampf(v.age_sec / std::max(0.001f, v.duration_sec), 0.0f, 1.0f);
    float sample = 0.0f;

    switch (v.type) {
        case FoleyEventType::SnowFootstep: {
            // Two-stage granular snow compression envelope + band-pass crunch
            const float env = std::sin(t_norm * 3.14159265f) * std::exp(-t_norm * 3.5f);
            const float noise = next_white_noise(v.rng_state);
            const float f = clampf(2.0f * std::sin(3.14159265f * v.base_freq_hz / sample_rate_hz_), 0.02f, 0.75f);
            v.bp_state_1 += f * (noise - v.bp_state_1 - 0.35f * v.bp_state_2);
            v.bp_state_2 += f * v.bp_state_1;
            // Micro ice-crystal crackles
            const float crackle = (std::abs(noise) > 0.92f) ? noise * 1.4f : 0.0f;
            sample = (v.bp_state_2 * 0.75f + crackle * 0.35f) * env;
            break;
        }
        case FoleyEventType::StoneFootstep: {
            const float env = std::exp(-t_norm * 14.0f);
            v.phase_a += kTwoPi * (v.base_freq_hz * (1.0f - t_norm * 0.35f)) * dt;
            const float thump = std::sin(v.phase_a);
            const float grit = next_white_noise(v.rng_state) * 0.25f * std::exp(-t_norm * 24.0f);
            sample = (thump * 0.8f + grit) * env;
            break;
        }
        case FoleyEventType::ParryClang: {
            // Inharmonic metallic partials (1.0, 2.756, 4.18) with FM shimmer
            const float env1 = std::exp(-t_norm * 5.2f);
            const float env2 = std::exp(-t_norm * 9.8f);
            v.phase_a += kTwoPi * v.base_freq_hz * dt;
            v.phase_b += kTwoPi * (v.base_freq_hz * 2.756f) * dt;
            v.phase_c += kTwoPi * (v.base_freq_hz * 4.183f) * dt;
            const float fm = std::sin(v.phase_b) * 1.8f * env2;
            const float metal = std::sin(v.phase_a + fm) * 0.55f * env1 +
                                std::sin(v.phase_b) * 0.28f * env2 +
                                std::sin(v.phase_c) * 0.17f * env2;
            const float strike = next_white_noise(v.rng_state) * std::exp(-t_norm * 45.0f) * 0.45f;
            sample = metal + strike;
            break;
        }
        case FoleyEventType::BladeSlash: {
            const float env = std::sin(t_norm * 3.14159265f);
            const float sweep_hz = v.base_freq_hz * (0.4f + 1.4f * std::sin(t_norm * 3.14159265f));
            const float f = clampf(2.0f * std::sin(3.14159265f * sweep_hz / sample_rate_hz_), 0.02f, 0.85f);
            const float noise = next_white_noise(v.rng_state);
            v.bp_state_1 += f * (noise - v.bp_state_1 - 0.22f * v.bp_state_2);
            v.bp_state_2 += f * v.bp_state_1;
            sample = v.bp_state_2 * env * 1.15f;
            break;
        }
        case FoleyEventType::BowTwang: {
            // Karplus-Strong waveguide plucked string
            const std::uint32_t read_idx = (v.ks_write_idx + 1u) % v.ks_delay_len;
            const float s0 = v.ks_buffer[v.ks_write_idx];
            const float s1 = v.ks_buffer[read_idx];
            const float damped = 0.992f * 0.5f * (s0 + s1);
            v.ks_buffer[v.ks_write_idx] = damped;
            v.ks_write_idx = read_idx;
            sample = damped * (1.0f - t_norm * 0.3f);
            break;
        }
        case FoleyEventType::WolfGrowl: {
            const float env = std::sin(t_norm * 3.14159265f);
            const float rasp_hz = v.base_freq_hz * (1.0f + 0.08f * std::sin(v.age_sec * 18.0f));
            v.phase_a += kTwoPi * rasp_hz * dt;
            // Sawtooth-like glottal pulse + formant filter
            const float saw = 2.0f * (v.phase_a / kTwoPi - std::floor(0.5f + v.phase_a / kTwoPi));
            const float breath = next_white_noise(v.rng_state) * 0.35f;
            v.lp_state += 0.14f * ((saw * 0.7f + breath) - v.lp_state);
            sample = std::tanh(v.lp_state * 1.8f) * env;
            break;
        }
        case FoleyEventType::FrostShatter: {
            const float env = std::exp(-t_norm * 6.5f);
            v.phase_a += kTwoPi * v.base_freq_hz * dt;
            v.phase_b += kTwoPi * (v.base_freq_hz * 1.618f) * dt;
            const float crystal = (std::sin(v.phase_a) * 0.5f + std::sin(v.phase_b) * 0.4f) * env;
            const float shards = next_white_noise(v.rng_state) * std::exp(-t_norm * 14.0f) * 0.6f;
            sample = crystal + shards;
            break;
        }
        case FoleyEventType::UiRuneChime: {
            const float env = std::exp(-t_norm * 5.0f) * std::min(1.0f, t_norm * 20.0f);
            v.phase_a += kTwoPi * v.base_freq_hz * dt;
            v.phase_b += kTwoPi * (v.base_freq_hz * 1.5f) * dt;
            sample = (std::sin(v.phase_a) * 0.65f + std::sin(v.phase_b) * 0.35f) * env;
            break;
        }
    }

    v.age_sec += dt;
    return clampf(sample * v.gain, -1.0f, 1.0f);
}

void FoleyModalSynthesizer::render_stereo(
    float* out_left,
    float* out_right,
    std::uint32_t frame_count) noexcept {
    if (!out_left || !out_right || frame_count == 0u) {
        return;
    }

    const float dt = 1.0f / sample_rate_hz_;
    double sum_sq = 0.0;

    for (std::uint32_t f = 0; f < frame_count; ++f) {
        float mix_l = 0.0f;
        float mix_r = 0.0f;

        for (auto& voice : voices_) {
            if (!voice.active) {
                continue;
            }
            const float mono = sample_voice(voice, dt);
            const float angle = (voice.pan + 1.0f) * 0.25f * 3.14159265f;
            mix_l += mono * std::cos(angle);
            mix_r += mono * std::sin(angle);
        }

        mix_l = std::tanh(mix_l);
        mix_r = std::tanh(mix_r);
        out_left[f] = mix_l;
        out_right[f] = mix_r;
        sum_sq += 0.5 * (static_cast<double>(mix_l) * mix_l + static_cast<double>(mix_r) * mix_r);
    }

    last_rms_level_ = static_cast<float>(std::sqrt(sum_sq / static_cast<double>(frame_count)));
}

void FoleyModalSynthesizer::clear_all_voices() noexcept {
    for (auto& v : voices_) {
        v.active = false;
    }
    last_rms_level_ = 0.0f;
}

std::uint32_t FoleyModalSynthesizer::active_voice_count() const noexcept {
    std::uint32_t count = 0u;
    for (const auto& v : voices_) {
        if (v.active) {
            ++count;
        }
    }
    return count;
}

} // namespace droj::core::audio
