#include "droj/core/goap_utility_ai.hpp"

#include <algorithm>
#include <cmath>
#include <queue>
#include <unordered_map>

namespace droj::core::ai {

void WorldState::set(std::uint8_t bit, bool val) noexcept {
    if (bit >= 64u) return;
    const std::uint64_t mask = std::uint64_t{1} << bit;
    care_mask |= mask;
    if (val) values |= mask;
    else values &= ~mask;
}

bool WorldState::get(std::uint8_t bit) const noexcept {
    if (bit >= 64u) return false;
    return (values & (std::uint64_t{1} << bit)) != 0u;
}

bool WorldState::is_care(std::uint8_t bit) const noexcept {
    if (bit >= 64u) return false;
    return (care_mask & (std::uint64_t{1} << bit)) != 0u;
}

bool WorldState::satisfies(const WorldState& goal) const noexcept {
    return ((values ^ goal.values) & goal.care_mask) == 0u;
}

std::uint32_t WorldState::mismatch_count(const WorldState& goal) const noexcept {
    const std::uint64_t diff = (values ^ goal.values) & goal.care_mask;
#if defined(__GNUC__) || defined(__clang__)
    return static_cast<std::uint32_t>(__builtin_popcountll(diff));
#else
    std::uint32_t count = 0;
    std::uint64_t v = diff;
    while (v != 0u) {
        v &= (v - 1u);
        ++count;
    }
    return count;
#endif
}

WorldState WorldState::apply_effects(const WorldState& effects) const noexcept {
    WorldState next = *this;
    next.values = (next.values & ~effects.care_mask) | (effects.values & effects.care_mask);
    next.care_mask |= effects.care_mask;
    return next;
}

void GoapPlanner::clear_actions() {
    _actions.clear();
}

void GoapPlanner::register_action(GoapAction action) {
    _actions.push_back(std::move(action));
}

namespace {
struct PlanNode {
    WorldState state;
    float g{0.0f};
    float f{0.0f};
    int parent{-1};
    int action_idx{-1};
};

struct QueueEntry {
    float f;
    int node_idx;
    bool operator>(const QueueEntry& other) const noexcept { return f > other.f; }
};

struct WorldStateHash {
    std::size_t operator()(const WorldState& ws) const noexcept {
        return std::hash<std::uint64_t>{}(ws.values) ^ (std::hash<std::uint64_t>{}(ws.care_mask) * 0x9e3779b97f4a7c15ULL);
    }
};
} // namespace

GoapPlanResult GoapPlanner::plan(
    const WorldState& start_state,
    const WorldState& goal_state,
    std::uint32_t max_iterations) const {
    GoapPlanResult result;
    if (start_state.satisfies(goal_state)) {
        result.success = true;
        return result;
    }

    std::vector<PlanNode> nodes;
    nodes.reserve(128);
    nodes.push_back(PlanNode{
        start_state,
        0.0f,
        static_cast<float>(start_state.mismatch_count(goal_state)),
        -1,
        -1
    });

    std::priority_queue<QueueEntry, std::vector<QueueEntry>, std::greater<QueueEntry>> open;
    open.push(QueueEntry{nodes[0].f, 0});

    std::unordered_map<WorldState, float, WorldStateHash> best_g;
    best_g.emplace(start_state, 0.0f);

    std::uint32_t iterations = 0;
    while (!open.empty() && iterations < max_iterations) {
        ++iterations;
        const QueueEntry top = open.top();
        open.pop();

        const int current_idx = top.node_idx;
        const WorldState current_state = nodes[current_idx].state;
        const float current_g = nodes[current_idx].g;

        if (current_state.satisfies(goal_state)) {
            result.success = true;
            result.total_cost = current_g;
            int cursor = current_idx;
            while (cursor > 0) {
                const auto& act = _actions[nodes[cursor].action_idx];
                result.action_ids.push_back(act.action_id);
                result.action_names.push_back(act.name);
                cursor = nodes[cursor].parent;
            }
            std::reverse(result.action_ids.begin(), result.action_ids.end());
            std::reverse(result.action_names.begin(), result.action_names.end());
            return result;
        }

        for (std::size_t i = 0; i < _actions.size(); ++i) {
            const GoapAction& act = _actions[i];
            if (!current_state.satisfies(act.preconditions)) {
                continue;
            }
            const WorldState next_state = current_state.apply_effects(act.effects);
            const float next_g = current_g + std::max(0.01f, act.cost);

            auto it = best_g.find(next_state);
            if (it != best_g.end() && next_g >= it->second) {
                continue;
            }
            best_g[next_state] = next_g;

            const float h = static_cast<float>(next_state.mismatch_count(goal_state));
            const int new_idx = static_cast<int>(nodes.size());
            nodes.push_back(PlanNode{next_state, next_g, next_g + h, current_idx, static_cast<int>(i)});
            open.push(QueueEntry{next_g + h, new_idx});
        }
    }

    return result;
}

float UtilityConsideration::evaluate(float raw_value) const noexcept {
    const float span = std::max(1e-5f, max_input - min_input);
    const float x = std::clamp((raw_value - min_input) / span, 0.0f, 1.0f);

    float y = x;
    switch (curve) {
        case CurveType::Linear:
            y = slope * x;
            break;
        case CurveType::Quadratic:
            y = std::pow(x, exponent);
            break;
        case CurveType::Logistic: {
            const float k = std::max(0.5f, slope * 10.0f);
            y = 1.0f / (1.0f + std::exp(-k * (x - midpoint)));
            break;
        }
        case CurveType::Inverse:
            y = 1.0f - std::pow(x, exponent);
            break;
    }
    return std::clamp(y, 0.0f, 1.0f);
}

void UtilityEvaluator::clear() {
    _actions.clear();
}

void UtilityEvaluator::add_action(UtilityAction action) {
    _actions.push_back(std::move(action));
}

float UtilityEvaluator::score_action(const UtilityAction& action, const std::vector<float>& inputs) noexcept {
    if (action.considerations.empty()) {
        return action.base_weight;
    }

    float product = 1.0f;
    const std::size_t count = std::min(action.considerations.size(), inputs.size());
    for (std::size_t i = 0; i < count; ++i) {
        const float score = action.considerations[i].evaluate(inputs[i]);
        product *= score;
        if (product <= 1e-5f) {
            return 0.0f;
        }
    }

    // Компенсационный фактор Dave Mark: предотвращает деградацию при множестве факторов
    const float mod_factor = 1.0f - (1.0f / static_cast<float>(count));
    const float makeup = (1.0f - product) * mod_factor;
    const float compensated = product + (makeup * product);
    return compensated * action.base_weight;
}

UtilityDecision UtilityEvaluator::select_best(const std::vector<float>& input_values_per_consideration_flat) const {
    UtilityDecision best;
    std::size_t offset = 0;

    for (const auto& act : _actions) {
        std::vector<float> slice;
        const std::size_t need = act.considerations.size();
        slice.reserve(need);
        for (std::size_t i = 0; i < need; ++i) {
            const float val = (offset + i < input_values_per_consideration_flat.size())
                ? input_values_per_consideration_flat[offset + i]
                : 0.5f;
            slice.push_back(val);
        }
        offset += need;

        const float score = score_action(act, slice);
        if (score > best.score) {
            best.score = score;
            best.action_id = act.id;
            best.action_name = act.name;
        }
    }
    return best;
}

} // namespace droj::core::ai
