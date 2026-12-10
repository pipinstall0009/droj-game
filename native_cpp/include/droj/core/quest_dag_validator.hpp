#pragma once

#include <cstdint>
#include <string>
#include <unordered_map>
#include <vector>

namespace droj::core::quests {

struct QuestStageNodeCpp {
  std::string id{};
  bool is_terminal_success{false};
  bool is_terminal_fail{false};
  std::vector<std::string> next_stage_ids{};
};

struct QuestDagReport {
  bool valid{false};
  bool has_cycle{false};
  bool has_unreachable_stage{false};
  bool has_dead_end_softlock{false};
  std::vector<std::string> topological_order{};
  std::string error_message{};
};

class QuestDagValidator {
public:
  // Validates: (1) start exists, (2) all edges valid, (3) acyclic (Kahn),
  // (4) all stages reachable from start, (5) every non-terminal stage reaches a terminal stage.
  [[nodiscard]] static QuestDagReport validate_quest_graph(
      const std::string& start_stage_id,
      const std::vector<QuestStageNodeCpp>& stages);
};

} // namespace droj::core::quests
