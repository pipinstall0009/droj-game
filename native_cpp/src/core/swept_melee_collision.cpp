#include "droj/core/swept_melee_collision.hpp"

#include <algorithm>
#include <cmath>

namespace droj::core::combat {

namespace {
inline Vec3c lerp_v(const Vec3c& a, const Vec3c& b, float t) noexcept {
    return {a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t};
}

inline Vec3c sub_v(const Vec3c& a, const Vec3c& b) noexcept {
    return {a.x - b.x, a.y - b.y, a.z - b.z};
}

inline float dot_v(const Vec3c& a, const Vec3c& b) noexcept {
    return a.x * b.x + a.y * b.y + a.z * b.z;
}

inline Vec3c norm_v(const Vec3c& v) noexcept {
    const float len = std::sqrt(dot_v(v, v));
    if (len < 1e-6f) {
        return {0.0f, 1.0f, 0.0f};
    }
    return {v.x / len, v.y / len, v.z / len};
}
} // namespace

void SweptMeleeCollisionSolver::begin_swing(std::uint32_t swing_id) noexcept {
    swing_id_ = swing_id;
    hit_entities_.clear();
}

void SweptMeleeCollisionSolver::set_substep_count(std::uint32_t substeps) noexcept {
    substeps_ = std::clamp<std::uint32_t>(substeps, 1u, 16u);
}

bool SweptMeleeCollisionSolver::was_entity_hit_in_swing(std::uint32_t entity_id) const noexcept {
    return std::find(hit_entities_.begin(), hit_entities_.end(), entity_id) != hit_entities_.end();
}

float SweptMeleeCollisionSolver::zone_multiplier(HitZoneType zone) noexcept {
    switch (zone) {
        case HitZoneType::Head: return 1.65f;
        case HitZoneType::Torso: return 1.0f;
        case HitZoneType::Limb: return 0.78f;
        case HitZoneType::Shield: return 0.35f;
    }
    return 1.0f;
}

float SweptMeleeCollisionSolver::segment_segment_dist_sq(
    const Vec3c& p1, const Vec3c& q1,
    const Vec3c& p2, const Vec3c& q2,
    Vec3c& out_c1, Vec3c& out_c2) noexcept {
    // Ericson's Real-Time Collision Detection closest points between two 3D segments
    const Vec3c d1 = sub_v(q1, p1);
    const Vec3c d2 = sub_v(q2, p2);
    const Vec3c r = sub_v(p1, p2);
    const float a = dot_v(d1, d1);
    const float e = dot_v(d2, d2);
    const float f = dot_v(d2, r);

    float s = 0.0f;
    float t = 0.0f;

    if (a <= 1e-6f && e <= 1e-6f) {
        out_c1 = p1;
        out_c2 = p2;
        return dot_v(sub_v(out_c1, out_c2), sub_v(out_c1, out_c2));
    }
    if (a <= 1e-6f) {
        s = 0.0f;
        t = std::clamp(f / e, 0.0f, 1.0f);
    } else {
        const float c = dot_v(d1, r);
        if (e <= 1e-6f) {
            t = 0.0f;
            s = std::clamp(-c / a, 0.0f, 1.0f);
        } else {
            const float b = dot_v(d1, d2);
            const float denom = a * e - b * b;
            s = (denom != 0.0f) ? std::clamp((b * f - c * e) / denom, 0.0f, 1.0f) : 0.0f;
            t = (b * s + f) / e;
            if (t < 0.0f) {
                t = 0.0f;
                s = std::clamp(-c / a, 0.0f, 1.0f);
            } else if (t > 1.0f) {
                t = 1.0f;
                s = std::clamp((b - c) / a, 0.0f, 1.0f);
            }
        }
    }

    out_c1 = {p1.x + d1.x * s, p1.y + d1.y * s, p1.z + d1.z * s};
    out_c2 = {p2.x + d2.x * t, p2.y + d2.y * t, p2.z + d2.z * t};
    const Vec3c diff = sub_v(out_c1, out_c2);
    return dot_v(diff, diff);
}

std::vector<SweptHitContact> SweptMeleeCollisionSolver::sweep_blade_against_hurtboxes(
    const BladeSegmentSample& prev_blade,
    const BladeSegmentSample& curr_blade,
    float blade_radius,
    const std::vector<HurtboxCapsule>& hurtboxes) {
    std::vector<SweptHitContact> contacts;
    const float r_blade = std::max(0.01f, blade_radius);

    for (std::uint32_t step = 0; step <= substeps_; ++step) {
        const float t = static_cast<float>(step) / static_cast<float>(substeps_);
        const Vec3c sb_base = lerp_v(prev_blade.base, curr_blade.base, t);
        const Vec3c sb_tip = lerp_v(prev_blade.tip, curr_blade.tip, t);

        for (const auto& hb : hurtboxes) {
            if (was_entity_hit_in_swing(hb.entity_id)) {
                continue;
            }
            const float combined_r = r_blade + std::max(0.05f, hb.radius);
            Vec3c c1{}, c2{};
            const float d2 = segment_segment_dist_sq(sb_base, sb_tip, hb.a, hb.b, c1, c2);
            if (d2 <= combined_r * combined_r) {
                hit_entities_.push_back(hb.entity_id);
                const Vec3c normal = norm_v(sub_v(c1, c2));
                const Vec3c attack_dir = norm_v(sub_v(c2, sb_base));
                const float facing_dot = dot_v(norm_v(hb.forward_dir), attack_dir);
                const bool backstab = facing_dot > 0.45f;

                contacts.push_back({
                    hb.entity_id,
                    hb.zone,
                    t,
                    c2,
                    normal,
                    zone_multiplier(hb.zone) * (backstab ? 1.5f : 1.0f),
                    backstab,
                });
            }
        }
    }
    return contacts;
}

} // namespace droj::core::combat
