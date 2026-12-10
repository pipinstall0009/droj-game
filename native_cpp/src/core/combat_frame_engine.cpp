#include "droj/core/combat_frame_engine.hpp"

#include <algorithm>

namespace droj::core::combat {

void CombatFrameEngine::reset() {
    _phase = CombatPhase::Idle;
    _phase_timer = 0.0f;
    _combo_step = 0;
    _combo_reset_timer = 0.0f;
    _poise = _max_poise;
    _poise_regen_delay = 0.0f;
    _pending_status_dmg = 0.0f;
    _input_buffer.clear();
    _statuses.clear();
}

std::uint8_t CombatFrameEngine::priority_of(CombatActionType action) noexcept {
    switch (action) {
        case CombatActionType::Dash: return 4u;
        case CombatActionType::Parry: return 3u;
        case CombatActionType::Attack: return 2u;
        case CombatActionType::Interact: return 1u;
        default: return 0u;
    }
}

void CombatFrameEngine::queue_input(CombatActionType action, float buffer_window_sec) {
    if (action == CombatActionType::None) return;
    _input_buffer.push_back(BufferedInput{
        action,
        std::clamp(buffer_window_sec, 0.02f, 0.6f),
        priority_of(action)
    });
}

void CombatFrameEngine::step(float dt_sec) {
    const float dt = std::max(0.0f, dt_sec);

    for (auto& inp : _input_buffer) {
        inp.ttl_sec -= dt;
    }
    _input_buffer.erase(
        std::remove_if(_input_buffer.begin(), _input_buffer.end(),
            [](const BufferedInput& b) { return b.ttl_sec <= 0.0f; }),
        _input_buffer.end()
    );

    if (_combo_reset_timer > 0.0f) {
        _combo_reset_timer -= dt;
        if (_combo_reset_timer <= 0.0f) {
            _combo_step = 0;
        }
    }

    if (_poise_regen_delay > 0.0f) {
        _poise_regen_delay -= dt;
    } else if (_phase != CombatPhase::Staggered && _poise < _max_poise) {
        _poise = std::min(_max_poise, _poise + 22.0f * dt);
    }

    // Обновление статусных эффектов
    for (auto& st : _statuses) {
        const float tick = std::min(dt, st.remaining_sec);
        _pending_status_dmg += st.dps * static_cast<float>(st.stacks) * tick;
        st.remaining_sec -= dt;
    }
    _statuses.erase(
        std::remove_if(_statuses.begin(), _statuses.end(),
            [](const StatusInstance& s) { return s.remaining_sec <= 0.0f; }),
        _statuses.end()
    );

    if (_phase != CombatPhase::Idle) {
        _phase_timer -= dt;
        if (_phase_timer <= 0.0f) {
            switch (_phase) {
                case CombatPhase::Startup:
                    _phase = CombatPhase::Active;
                    _phase_timer = 0.11f;
                    break;
                case CombatPhase::Active:
                    _phase = CombatPhase::Recovery;
                    _phase_timer = 0.16f;
                    break;
                case CombatPhase::Recovery:
                case CombatPhase::ParryWindow:
                case CombatPhase::DashIFrames:
                    _phase = CombatPhase::Idle;
                    _phase_timer = 0.0f;
                    break;
                case CombatPhase::Staggered:
                    _phase = CombatPhase::Idle;
                    _phase_timer = 0.0f;
                    _poise = _max_poise;
                    break;
                default:
                    _phase = CombatPhase::Idle;
                    break;
            }
        }
    }

    try_consume_buffered_input();
}

void CombatFrameEngine::try_consume_buffered_input() {
    if (_input_buffer.empty()) return;

    // Dash может прерывать Recovery, но не Staggered
    const bool can_dash_cancel = (_phase == CombatPhase::Idle || _phase == CombatPhase::Recovery);
    if (_phase == CombatPhase::Staggered) return;

    auto best_it = std::max_element(
        _input_buffer.begin(),
        _input_buffer.end(),
        [](const BufferedInput& a, const BufferedInput& b) { return a.priority < b.priority; }
    );

    const CombatActionType best_action = best_it->action;
    if (best_action == CombatActionType::Dash && can_dash_cancel) {
        _input_buffer.erase(best_it);
        start_action(CombatActionType::Dash);
        return;
    }

    if (_phase == CombatPhase::Idle) {
        _input_buffer.erase(best_it);
        start_action(best_action);
    }
}

void CombatFrameEngine::start_action(CombatActionType action) {
    switch (action) {
        case CombatActionType::Dash:
            _phase = CombatPhase::DashIFrames;
            _phase_timer = 0.24f;
            break;
        case CombatActionType::Parry:
            _phase = CombatPhase::ParryWindow;
            _phase_timer = 0.22f;
            break;
        case CombatActionType::Attack:
            _combo_step = static_cast<std::uint8_t>((_combo_step % 3u) + 1u);
            _combo_reset_timer = 1.15f;
            _phase = CombatPhase::Startup;
            _phase_timer = (_combo_step == 3u) ? 0.15f : 0.09f;
            break;
        default:
            break;
    }
}

HitResolution CombatFrameEngine::resolve_incoming_hit(
    float raw_damage,
    float poise_damage,
    float crit_chance,
    std::uint64_t rng_roll_seed) noexcept {
    HitResolution res;
    if (_phase == CombatPhase::DashIFrames) {
        res.evaded_by_iframes = true;
        return res;
    }

    if (_phase == CombatPhase::ParryWindow) {
        res.parried = true;
        _poise = std::min(_max_poise, _poise + 25.0f);
        return res;
    }

    res.landed = true;
    // Детерминированный XorShift64 для проверки крита
    std::uint64_t x = rng_roll_seed ^ 0x9e3779b97f4a7c15ULL;
    x ^= x >> 12;
    x ^= x << 25;
    x ^= x >> 27;
    const float roll = static_cast<float>((x * 0x2545F4914F6CDD1DULL) & 0xFFFFu) / 65535.0f;

    res.is_critical = roll < std::clamp(crit_chance, 0.0f, 1.0f);
    res.final_damage = raw_damage * (res.is_critical ? 1.75f : 1.0f);
    res.poise_damage = poise_damage;

    _poise_regen_delay = 1.8f;
    _poise -= poise_damage;
    if (_poise <= 0.0f) {
        _poise = 0.0f;
        _phase = CombatPhase::Staggered;
        _phase_timer = 0.85f;
        res.triggered_stagger = true;
    }
    return res;
}

void CombatFrameEngine::apply_status(StatusEffectType type, float duration_sec, float dps) {
    for (auto& st : _statuses) {
        if (st.type == type) {
            st.remaining_sec = std::max(st.remaining_sec, duration_sec);
            st.dps = std::max(st.dps, dps);
            st.stacks = std::min<std::uint32_t>(5u, st.stacks + 1u);
            return;
        }
    }
    _statuses.push_back(StatusInstance{type, std::max(0.1f, duration_sec), std::max(0.0f, dps), 1u});
}

float CombatFrameEngine::consume_pending_status_damage() noexcept {
    const float out = _pending_status_dmg;
    _pending_status_dmg = 0.0f;
    return out;
}

float CombatFrameEngine::combo_damage_multiplier() const noexcept {
    switch (_combo_step) {
        case 1u: return 1.0f;
        case 2u: return 1.22f;
        case 3u: return 1.65f;
        default: return 1.0f;
    }
}

} // namespace droj::core::combat
