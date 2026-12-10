#include "droj/core/procedural_music_sequencer.hpp"

#include <algorithm>
#include <cmath>

namespace droj::core::audio {

namespace {
constexpr float kTwoPi = 6.28318530717958647692f;

inline float clampf(float v, float lo, float hi) noexcept {
    return std::clamp(v, lo, hi);
}
} // namespace

NordicMusicSynthesizer::NordicMusicSynthesizer(float sample_rate_hz)
    : sample_rate_hz_(std::max(8000.0f, sample_rate_hz)) {}

void NordicMusicSynthesizer::set_context(const SequencerContext& ctx) noexcept {
    ctx_ = ctx;
    ctx_.bpm = clampf(ctx.bpm, 45.0f, 180.0f);
    ctx_.combat_tension = clampf(ctx.combat_tension, 0.0f, 1.0f);
    ctx_.blizzard_intensity = clampf(ctx.blizzard_intensity, 0.0f, 1.0f);
}

void NordicMusicSynthesizer::reset() noexcept {
    step_timer_sec_ = 0.0;
    step_index_ = 0u;
    drone_phase_ = 0.0f;
    drone_sub_phase_ = 0.0f;
    tagel_phase_ = 0.0f;
    tagel_env_ = 0.0f;
    drum_phase_ = 0.0f;
    drum_env_ = 0.0f;
    chime_phase_ = 0.0f;
    chime_env_ = 0.0f;
    last_peak_ = 0.0f;
}

float NordicMusicSynthesizer::midi_to_hz(int midi_note) noexcept {
    return 440.0f * std::pow(2.0f, static_cast<float>(midi_note - 69) / 12.0f);
}

int NordicMusicSynthesizer::scale_degree_to_midi(
    NordicScaleMode mode, int degree, int octave_offset) noexcept {
    static constexpr int kDorian[7] = {0, 2, 3, 5, 7, 9, 10};
    static constexpr int kAeolian[7] = {0, 2, 3, 5, 7, 8, 10};
    static constexpr int kPhrygianDom[7] = {0, 1, 4, 5, 7, 8, 10};

    int root = 50; // D3
    const int* intervals = kDorian;
    if (mode == NordicScaleMode::AAeolian) {
        root = 45; // A2
        intervals = kAeolian;
    } else if (mode == NordicScaleMode::EPhrygianDominant) {
        root = 52; // E3
        intervals = kPhrygianDom;
    }

    const int deg = ((degree % 7) + 7) % 7;
    return root + intervals[deg] + octave_offset * 12;
}

void NordicMusicSynthesizer::advance_step() noexcept {
    static constexpr int kMelodyPattern[16] = {0, 2, 4, 3, 0, 5, 4, 2, 1, 3, 4, 6, 4, 2, 1, 0};
    const std::uint32_t s = step_index_ % 16u;

    // Trigger bowed tagelharpa motif on even eighth-notes
    if ((s % 2u) == 0u) {
        const int midi = scale_degree_to_midi(ctx_.scale, kMelodyPattern[s], 0);
        tagel_freq_hz_ = midi_to_hz(midi);
        tagel_env_ = 1.0f;
    }

    // Trigger Nordic war drum during combat tension
    if (ctx_.combat_tension > 0.15f && (s == 0u || s == 4u || s == 6u || s == 10u || s == 12u)) {
        drum_env_ = 0.35f + ctx_.combat_tension * 0.65f;
        drum_phase_ = 0.0f;
    }

    // Trigger icy wind chime during blizzard or exploration
    if (ctx_.blizzard_intensity > 0.2f && (s == 3u || s == 11u)) {
        const int chime_midi = scale_degree_to_midi(ctx_.scale, kMelodyPattern[s], 2);
        chime_freq_hz_ = midi_to_hz(chime_midi);
        chime_env_ = 0.55f + ctx_.blizzard_intensity * 0.45f;
    }

    ++step_index_;
}

void NordicMusicSynthesizer::render_stereo_block(
    float* out_left, float* out_right, std::uint32_t frame_count) noexcept {
    if (!out_left || !out_right || frame_count == 0u) {
        return;
    }

    const double dt = 1.0 / static_cast<double>(sample_rate_hz_);
    const double step_dur_sec = 60.0 / static_cast<double>(ctx_.bpm) / 2.0; // eighth note
    const float root_hz = midi_to_hz(scale_degree_to_midi(ctx_.scale, 0, -1));
    float peak = 0.0f;

    for (std::uint32_t i = 0; i < frame_count; ++i) {
        step_timer_sec_ += dt;
        if (step_timer_sec_ >= step_dur_sec) {
            step_timer_sec_ -= step_dur_sec;
            advance_step();
        }

        const float fdt = static_cast<float>(dt);

        // 1. Deep Nordic Drone (root + fifth)
        drone_phase_ += kTwoPi * root_hz * fdt;
        drone_sub_phase_ += kTwoPi * (root_hz * 1.498f) * fdt;
        if (drone_phase_ > kTwoPi) drone_phase_ -= kTwoPi;
        if (drone_sub_phase_ > kTwoPi) drone_sub_phase_ -= kTwoPi;
        const float drone = (std::sin(drone_phase_) * 0.6f + std::sin(drone_sub_phase_) * 0.3f) * 0.25f;

        // 2. Bowed Tagelharpa (rich odd harmonics + soft bow envelope)
        tagel_phase_ += kTwoPi * tagel_freq_hz_ * fdt;
        if (tagel_phase_ > kTwoPi) tagel_phase_ -= kTwoPi;
        const float bow_wave = std::sin(tagel_phase_) * 0.65f +
                               std::sin(tagel_phase_ * 2.0f) * 0.25f +
                               std::sin(tagel_phase_ * 3.0f) * 0.15f;
        const float tagel = bow_wave * tagel_env_ * 0.22f;
        tagel_env_ *= std::exp(-2.8f * fdt);

        // 3. War Drum (pitch-swept membrane)
        const float drum_hz = 52.0f + drum_env_ * 46.0f;
        drum_phase_ += kTwoPi * drum_hz * fdt;
        if (drum_phase_ > kTwoPi) drum_phase_ -= kTwoPi;
        const float drum = std::sin(drum_phase_) * drum_env_ * 0.45f;
        drum_env_ *= std::exp(-7.5f * fdt);

        // 4. Ice Chimes
        chime_phase_ += kTwoPi * chime_freq_hz_ * fdt;
        if (chime_phase_ > kTwoPi) chime_phase_ -= kTwoPi;
        const float chime = std::sin(chime_phase_) * chime_env_ * 0.14f;
        chime_env_ *= std::exp(-4.2f * fdt);

        const float l = std::tanh(drone + drum + tagel * 0.85f + chime * 0.45f);
        const float r = std::tanh(drone + drum + tagel * 0.55f + chime * 0.85f);
        out_left[i] = l;
        out_right[i] = r;
        peak = std::max(peak, std::max(std::abs(l), std::abs(r)));
    }

    last_peak_ = peak;
}

} // namespace droj::core::audio
