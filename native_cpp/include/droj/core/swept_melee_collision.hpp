#pragma once

#include <array>
#include <cstdint>
#include <vector>

namespace droj::core::combat {

enum class HitZoneType : std::uint8_t {
    Torso = 0,
    Head = 1,
    Limb = 2,
    Shield = 3
};

struct Vec3c {
    float x{0.0f};
    float y{0.0f};
    float z{0.0f};
};

struct BladeSegmentSample {
    Vec3c base{};
    Vec3c tip{};
};

struct HurtboxCapsule {
    std::uint32_t entity_id{0u};
    Vec3c a{};
    Vec3c b{};
    float radius{0.35f};
    HitZoneType zone{HitZoneType::Torso};
    Vec3c forward_dir{0.0f, 0.0f, -1.0f};
};

struct SweptHitContact {
    std::uint32_t target_entity_id{0u};
    HitZoneType zone{HitZoneType::Torso};
    float sweep_t{0.0f};
    Vec3c impact_point{};
    Vec3c impact_normal{};
    float zone_damage_multiplier{1.0f};
    bool is_backstab{false};
};

class SweptMeleeCollisionSolver {
public:
    SweptMeleeCollisionSolver() = default;

    void begin_swing(std::uint32_t swing_id) noexcept;
    void set_substep_count(std::uint32_t substeps) noexcept;

    [[nodiscard]] std::vector<SweptHitContact> sweep_blade_against_hurtboxes(
        const BladeSegmentSample& prev_blade,
        const BladeSegmentSample& curr_blade,
        float blade_radius,
        const std::vector<HurtboxCapsule>& hurtboxes);

    [[nodiscard]] bool was_entity_hit_in_swing(std::uint32_t entity_id) const noexcept;
    [[nodiscard]] std::uint32_t current_swing_id() const noexcept { return swing_id_; }

private:
    std::uint32_t swing_id_{0u};
    std::uint32_t substeps_{5u};
    std::vector<std::uint32_t> hit_entities_{};

    [[nodiscard]] static float segment_segment_dist_sq(
        const Vec3c& p1, const Vec3c& q1,
        const Vec3c& p2, const Vec3c& q2,
        Vec3c& out_c1, Vec3c& out_c2) noexcept;

    [[nodiscard]] static float zone_multiplier(HitZoneType zone) noexcept;
};

} // namespace droj::core::combat
