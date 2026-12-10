#include "droj/core/vfx_particle_field.hpp"

#include <algorithm>
#include <cmath>

namespace droj::core::vfx {

namespace {
inline float clampf(float v, float lo, float hi) noexcept {
    return std::clamp(v, lo, hi);
}
} // namespace

ParticleFieldSimulator::ParticleFieldSimulator(std::uint32_t capacity)
    : particles_(std::max<std::uint32_t>(64u, capacity)) {}

float ParticleFieldSimulator::next_rand01(std::uint32_t& state) noexcept {
    state ^= state << 13u;
    state ^= state >> 17u;
    state ^= state << 5u;
    return static_cast<float>(state & 0x00FFFFFFu) / static_cast<float>(0x01000000u);
}

void ParticleFieldSimulator::eval_curl_noise(
    float x, float y, float z, float t,
    float& out_x, float& out_y, float& out_z) noexcept {
    // Divergence-free trigonometric curl potential approximation
    const float sx = std::sin(y * 1.3f + t * 1.1f) * std::cos(z * 1.1f - t * 0.7f);
    const float sy = std::sin(z * 1.2f - t * 0.9f) * std::cos(x * 1.4f + t * 0.6f);
    const float sz = std::sin(x * 1.1f + t * 0.8f) * std::cos(y * 1.3f - t * 1.0f);
    out_x = sy - sz;
    out_y = sz - sx;
    out_z = sx - sy;
}

void ParticleFieldSimulator::spawn_burst(const ParticleBurstRequest& req) noexcept {
    if (particles_.empty() || req.count == 0u) {
        return;
    }

    const float d_len = std::sqrt(req.dir_x * req.dir_x + req.dir_y * req.dir_y + req.dir_z * req.dir_z);
    const float ndx = (d_len > 0.0001f) ? (req.dir_x / d_len) : 0.0f;
    const float ndy = (d_len > 0.0001f) ? (req.dir_y / d_len) : 1.0f;
    const float ndz = (d_len > 0.0001f) ? (req.dir_z / d_len) : 0.0f;

    std::uint32_t rng = (req.seed == 0u) ? 0xCAFEBABEu : req.seed;

    for (std::uint32_t i = 0; i < req.count; ++i) {
        VfxParticle& p = particles_[cursor_];
        cursor_ = (cursor_ + 1u) % static_cast<std::uint32_t>(particles_.size());

        const float u1 = next_rand01(rng) * 2.0f - 1.0f;
        const float u2 = next_rand01(rng) * 2.0f - 1.0f;
        const float u3 = next_rand01(rng) * 2.0f - 1.0f;

        float vx = ndx + u1 * req.spread_rad;
        float vy = ndy + u2 * req.spread_rad;
        float vz = ndz + u3 * req.spread_rad;
        const float v_len = std::max(0.0001f, std::sqrt(vx * vx + vy * vy + vz * vz));
        const float speed = req.speed_min + next_rand01(rng) * std::max(0.0f, req.speed_max - req.speed_min);

        p.alive = true;
        p.kind = req.kind;
        p.px = req.origin_x + u1 * 0.08f;
        p.py = req.origin_y + u2 * 0.08f;
        p.pz = req.origin_z + u3 * 0.08f;
        p.vx = (vx / v_len) * speed;
        p.vy = (vy / v_len) * speed;
        p.vz = (vz / v_len) * speed;
        p.age_sec = 0.0f;
        p.lifetime_sec = std::max(0.05f, req.lifetime_sec * (0.75f + 0.5f * next_rand01(rng)));

        switch (req.kind) {
            case ParticleKind::SnowFlake:
                p.size = 0.06f;
                p.r = 0.90f; p.g = 0.95f; p.b = 1.0f; p.a = 0.85f;
                break;
            case ParticleKind::ParrySpark:
                p.size = 0.04f;
                p.r = 1.0f; p.g = 0.78f; p.b = 0.28f; p.a = 1.0f;
                break;
            case ParticleKind::FrostShard:
                p.size = 0.07f;
                p.r = 0.45f; p.g = 0.85f; p.b = 1.0f; p.a = 0.95f;
                break;
            case ParticleKind::CampfireEmber:
                p.size = 0.045f;
                p.r = 1.0f; p.g = 0.42f; p.b = 0.10f; p.a = 0.95f;
                break;
            case ParticleKind::BloodMist:
                p.size = 0.09f;
                p.r = 0.65f; p.g = 0.08f; p.b = 0.08f; p.a = 0.80f;
                break;
        }
    }
}

void ParticleFieldSimulator::step(
    float dt, float wind_x, float wind_y, float wind_z, float ground_y) noexcept {
    const float clamped_dt = clampf(dt, 0.0f, 0.05f);
    std::uint32_t alive = 0u;

    for (auto& p : particles_) {
        if (!p.alive) {
            continue;
        }

        p.age_sec += clamped_dt;
        if (p.age_sec >= p.lifetime_sec) {
            p.alive = false;
            continue;
        }

        float cx = 0.0f, cy = 0.0f, cz = 0.0f;
        eval_curl_noise(p.px, p.py, p.pz, p.age_sec, cx, cy, cz);

        float gravity = -9.8f;
        float drag = 0.85f;
        float turb_scale = 1.2f;
        float restitution = 0.35f;

        if (p.kind == ParticleKind::CampfireEmber) {
            gravity = 2.4f; // Buoyant thermal updraft
            drag = 1.4f;
            turb_scale = 2.6f;
        } else if (p.kind == ParticleKind::SnowFlake) {
            gravity = -1.6f;
            drag = 2.2f;
            turb_scale = 1.9f;
            restitution = 0.0f;
        } else if (p.kind == ParticleKind::ParrySpark) {
            gravity = -11.5f;
            drag = 0.45f;
            turb_scale = 0.6f;
            restitution = 0.55f;
        }

        p.vx += ((wind_x - p.vx) * drag + cx * turb_scale) * clamped_dt;
        p.vy += (gravity + (wind_y - p.vy) * drag * 0.4f + cy * turb_scale) * clamped_dt;
        p.vz += ((wind_z - p.vz) * drag + cz * turb_scale) * clamped_dt;

        p.px += p.vx * clamped_dt;
        p.py += p.vy * clamped_dt;
        p.pz += p.vz * clamped_dt;

        if (p.py < ground_y) {
            p.py = ground_y;
            p.vy = -p.vy * restitution;
            p.vx *= 0.72f;
            p.vz *= 0.72f;
        }

        const float life_frac = clampf(1.0f - (p.age_sec / p.lifetime_sec), 0.0f, 1.0f);
        p.a = life_frac;
        ++alive;
    }

    alive_count_ = alive;
}

void ParticleFieldSimulator::clear() noexcept {
    for (auto& p : particles_) {
        p.alive = false;
    }
    alive_count_ = 0u;
    cursor_ = 0u;
}

void ParticleFieldSimulator::copy_packed_positions(std::vector<float>& out_xyz) const {
    out_xyz.clear();
    out_xyz.reserve(static_cast<std::size_t>(alive_count_) * 3u);
    for (const auto& p : particles_) {
        if (!p.alive) {
            continue;
        }
        out_xyz.push_back(p.px);
        out_xyz.push_back(p.py);
        out_xyz.push_back(p.pz);
    }
}

} // namespace droj::core::vfx
