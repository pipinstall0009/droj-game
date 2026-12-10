#pragma once

#include <cstdint>
#include <string>
#include <vector>

namespace droj::core::combat {

enum class CombatInputKind : std::uint8_t {
    LightAttack = 0,
    HeavyAttack = 1,
    Dodge = 2,
    Deflect = 3,
    Riposte = 4
};

enum class AnimPhase : std::uint8_t {
    Idle = 0,
    Startup = 1,
    Active = 2,
    Recovery = 3
};

struct ComboNodeDef {
    std::uint32_t node_id{0u};
    std::string anim_state_name{};
    float startup_sec{0.14f};
    float active_sec{0.12f};
    float recovery_sec{0.24f};
    float cancel_start_sec{0.26f};
    float stamina_cost{14.0f};
    float damage_mult{1.0f};
    std::uint32_t next_light_id{0u};
    std::uint32_t next_heavy_id{0u};
    bool allow_dodge_cancel{true};
    bool allow_deflect_cancel{true};
};

struct BufferedInput {
    CombatInputKind kind{CombatInputKind::LightAttack};
    float ttl_sec{0.18f};
};

class ComboDagAndBuffer {
public:
    ComboDagAndBuffer() = default;

    void register_node(const ComboNodeDef& def);
    void build_default_nordic_sword_dag();

    void queue_input(CombatInputKind kind, float buffer_ttl_sec = 0.18f) noexcept;
    void step(float dt, float& io_stamina) noexcept;
    void force_reset() noexcept;

    [[nodiscard]] std::uint32_t current_node_id() const noexcept { return current_node_id_; }
    [[nodiscard]] AnimPhase current_phase() const noexcept { return current_phase_; }
    [[nodiscard]] bool is_hitbox_active() const noexcept { return current_phase_ == AnimPhase::Active; }
    [[nodiscard]] bool is_in_cancel_window() const noexcept;
    [[nodiscard]] std::string current_anim_name() const;

private:
    std::vector<ComboNodeDef> nodes_{};
    std::vector<BufferedInput> buffer_{};
    std::uint32_t current_node_id_{0u};
    AnimPhase current_phase_{AnimPhase::Idle};
    float node_elapsed_sec_{0.0f};

    [[nodiscard]] const ComboNodeDef* find_node(std::uint32_t id) const noexcept;
    bool try_consume_buffer(float& io_stamina) noexcept;
};

} // namespace droj::core::combat
