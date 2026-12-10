#include "droj/core/combo_dag_and_buffer.hpp"

#include <algorithm>

namespace droj::core::combat {

void ComboDagAndBuffer::register_node(const ComboNodeDef& def) {
    for (auto& existing : nodes_) {
        if (existing.node_id == def.node_id) {
            existing = def;
            return;
        }
    }
    nodes_.push_back(def);
}

void ComboDagAndBuffer::build_default_nordic_sword_dag() {
    nodes_.clear();
    register_node({1u, "slash_light_1", 0.12f, 0.10f, 0.22f, 0.24f, 12.0f, 1.00f, 2u, 10u, true, true});
    register_node({2u, "slash_light_2", 0.11f, 0.10f, 0.24f, 0.23f, 12.0f, 1.15f, 3u, 11u, true, true});
    register_node({3u, "slash_light_3_finisher", 0.16f, 0.14f, 0.34f, 0.38f, 18.0f, 1.45f, 0u, 0u, true, true});
    register_node({10u, "heavy_overhead_cleave", 0.28f, 0.14f, 0.38f, 0.48f, 26.0f, 1.85f, 0u, 11u, true, false});
    register_node({11u, "heavy_pommel_thrust", 0.22f, 0.12f, 0.32f, 0.40f, 22.0f, 1.65f, 0u, 0u, true, true});
    register_node({20u, "dodge_roll", 0.04f, 0.28f, 0.12f, 0.34f, 16.0f, 0.0f, 1u, 10u, false, true});
}

const ComboNodeDef* ComboDagAndBuffer::find_node(std::uint32_t id) const noexcept {
    for (const auto& n : nodes_) {
        if (n.node_id == id) {
            return &n;
        }
    }
    return nullptr;
}

void ComboDagAndBuffer::queue_input(CombatInputKind kind, float buffer_ttl_sec) noexcept {
    buffer_.push_back({kind, std::clamp(buffer_ttl_sec, 0.04f, 0.40f)});
}

bool ComboDagAndBuffer::is_in_cancel_window() const noexcept {
    if (current_node_id_ == 0u) {
        return true;
    }
    const ComboNodeDef* node = find_node(current_node_id_);
    if (!node) {
        return true;
    }
    return node_elapsed_sec_ >= node->cancel_start_sec;
}

std::string ComboDagAndBuffer::current_anim_name() const {
    if (current_node_id_ == 0u) {
        return "idle_locomotion";
    }
    const ComboNodeDef* node = find_node(current_node_id_);
    return node ? node->anim_state_name : "idle_locomotion";
}

void ComboDagAndBuffer::force_reset() noexcept {
    current_node_id_ = 0u;
    current_phase_ = AnimPhase::Idle;
    node_elapsed_sec_ = 0.0f;
    buffer_.clear();
}

bool ComboDagAndBuffer::try_consume_buffer(float& io_stamina) noexcept {
    if (buffer_.empty()) {
        return false;
    }

    const ComboNodeDef* curr = find_node(current_node_id_);
    for (std::size_t i = 0; i < buffer_.size(); ++i) {
        const CombatInputKind kind = buffer_[i].kind;
        std::uint32_t next_id = 0u;

        if (kind == CombatInputKind::Dodge) {
            if (!curr || curr->allow_dodge_cancel) {
                next_id = 20u;
            }
        } else if (kind == CombatInputKind::LightAttack) {
            next_id = curr ? curr->next_light_id : 1u;
        } else if (kind == CombatInputKind::HeavyAttack) {
            next_id = curr ? curr->next_heavy_id : 10u;
        }

        const ComboNodeDef* next_node = find_node(next_id);
        if (next_node && io_stamina >= next_node->stamina_cost) {
            io_stamina -= next_node->stamina_cost;
            current_node_id_ = next_node->node_id;
            node_elapsed_sec_ = 0.0f;
            current_phase_ = AnimPhase::Startup;
            buffer_.erase(buffer_.begin() + static_cast<std::ptrdiff_t>(i));
            return true;
        }
    }
    return false;
}

void ComboDagAndBuffer::step(float dt, float& io_stamina) noexcept {
    const float clamped_dt = std::clamp(dt, 0.0f, 0.05f);

    for (auto& b : buffer_) {
        b.ttl_sec -= clamped_dt;
    }
    buffer_.erase(
        std::remove_if(buffer_.begin(), buffer_.end(), [](const BufferedInput& b) {
            return b.ttl_sec <= 0.0f;
        }),
        buffer_.end());

    if (current_node_id_ == 0u) {
        try_consume_buffer(io_stamina);
        return;
    }

    node_elapsed_sec_ += clamped_dt;
    const ComboNodeDef* node = find_node(current_node_id_);
    if (!node) {
        force_reset();
        return;
    }

    const float active_end = node->startup_sec + node->active_sec;
    const float total_dur = active_end + node->recovery_sec;

    if (node_elapsed_sec_ < node->startup_sec) {
        current_phase_ = AnimPhase::Startup;
    } else if (node_elapsed_sec_ < active_end) {
        current_phase_ = AnimPhase::Active;
    } else if (node_elapsed_sec_ < total_dur) {
        current_phase_ = AnimPhase::Recovery;
    } else {
        current_node_id_ = 0u;
        current_phase_ = AnimPhase::Idle;
        node_elapsed_sec_ = 0.0f;
        try_consume_buffer(io_stamina);
        return;
    }

    if (is_in_cancel_window()) {
        try_consume_buffer(io_stamina);
    }
}

} // namespace droj::core::combat
