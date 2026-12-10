#pragma once

#include <cstdint>
#include <string>
#include <vector>

namespace droj::core::ai {

/// 64-битное состояние мира для сверхбыстрого GOAP-планировщика (без аллокаций словарей).
struct WorldState {
    std::uint64_t values{0};
    std::uint64_t care_mask{0};

    void set(std::uint8_t bit, bool val) noexcept;
    [[nodiscard]] bool get(std::uint8_t bit) const noexcept;
    [[nodiscard]] bool is_care(std::uint8_t bit) const noexcept;
    [[nodiscard]] bool satisfies(const WorldState& goal) const noexcept;
    [[nodiscard]] std::uint32_t mismatch_count(const WorldState& goal) const noexcept;

    [[nodiscard]] WorldState apply_effects(const WorldState& effects) const noexcept;

    bool operator==(const WorldState& other) const noexcept = default;
};

struct GoapAction {
    std::string name;
    float cost{1.0f};
    WorldState preconditions;
    WorldState effects;
    std::uint32_t action_id{0};
};

struct GoapPlanResult {
    bool success{false};
    float total_cost{0.0f};
    std::vector<std::uint32_t> action_ids;
    std::vector<std::string> action_names;
};

/// A* планировщик действий GOAP (Backward/Forward state-space search по 64-битным маскам).
class GoapPlanner {
public:
    void clear_actions();
    void register_action(GoapAction action);

    [[nodiscard]] GoapPlanResult plan(
        const WorldState& start_state,
        const WorldState& goal_state,
        std::uint32_t max_iterations = 512u) const;

private:
    std::vector<GoapAction> _actions;
};

enum class CurveType : std::uint8_t {
    Linear = 0,
    Quadratic = 1,
    Logistic = 2,
    Inverse = 3,
};

struct UtilityConsideration {
    std::string input_name;
    CurveType curve{CurveType::Linear};
    float min_input{0.0f};
    float max_input{1.0f};
    float slope{1.0f};
    float exponent{2.0f};
    float midpoint{0.5f};

    [[nodiscard]] float evaluate(float raw_value) const noexcept;
};

struct UtilityAction {
    std::string name;
    std::uint32_t id{0};
    float base_weight{1.0f};
    std::vector<UtilityConsideration> considerations;
};

struct UtilityDecision {
    std::uint32_t action_id{0};
    std::string action_name;
    float score{0.0f};
};

/// Оценщик Utility AI с кривыми отклика (Dave Mark) и компенсацией за число факторов.
class UtilityEvaluator {
public:
    void clear();
    void add_action(UtilityAction action);

    [[nodiscard]] UtilityDecision select_best(const std::vector<float>& input_values_per_consideration_flat) const;
    [[nodiscard]] static float score_action(const UtilityAction& action, const std::vector<float>& inputs) noexcept;

private:
    std::vector<UtilityAction> _actions;
};

} // namespace droj::core::ai
