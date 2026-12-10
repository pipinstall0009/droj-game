#include "droj/core/quest_dag_validator.hpp"
#include <queue>
#include <unordered_set>

namespace droj::core::quests {

QuestDagReport QuestDagValidator::validate_quest_graph(
    const std::string& start_stage_id,
    const std::vector<QuestStageNodeCpp>& stages) {
  QuestDagReport report{};
  std::unordered_map<std::string, const QuestStageNodeCpp*> by_id{};
  std::unordered_map<std::string, int> in_degree{};
  std::unordered_map<std::string, std::vector<std::string>> reverse_adj{};

  for (const auto& s : stages) {
    by_id[s.id] = &s;
    in_degree[s.id] = 0;
  }

  if (by_id.find(start_stage_id) == by_id.end()) {
    report.error_message = "Missing start_stage_id: " + start_stage_id;
    return report;
  }

  for (const auto& s : stages) {
    for (const auto& nxt : s.next_stage_ids) {
      if (by_id.find(nxt) == by_id.end()) {
        report.error_message = "Dangling edge from " + s.id + " to " + nxt;
        return report;
      }
      ++in_degree[nxt];
      reverse_adj[nxt].push_back(s.id);
    }
  }

  // Kahn's topological sort
  std::queue<std::string> q{};
  for (const auto& [id, deg] : in_degree) {
    if (deg == 0) {
      q.push(id);
    }
  }

  while (!q.empty()) {
    const std::string curr = q.front();
    q.pop();
    report.topological_order.push_back(curr);
    for (const auto& nxt : by_id[curr]->next_stage_ids) {
      --in_degree[nxt];
      if (in_degree[nxt] == 0) {
        q.push(nxt);
      }
    }
  }

  if (report.topological_order.size() != stages.size()) {
    report.has_cycle = true;
    report.error_message = "Quest graph contains a cycle.";
    return report;
  }

  // Forward BFS reachability from start_stage_id
  std::unordered_set<std::string> reachable{};
  std::queue<std::string> rq{};
  reachable.insert(start_stage_id);
  rq.push(start_stage_id);
  while (!rq.empty()) {
    const std::string curr = rq.front();
    rq.pop();
    for (const auto& nxt : by_id[curr]->next_stage_ids) {
      if (reachable.insert(nxt).second) {
        rq.push(nxt);
      }
    }
  }
  if (reachable.size() != stages.size()) {
    report.has_unreachable_stage = true;
    report.error_message = "Quest graph has unreachable stages.";
    return report;
  }

  // Reverse BFS from terminal stages to detect dead-end soft-locks
  std::unordered_set<std::string> can_finish{};
  std::queue<std::string> tq{};
  for (const auto& s : stages) {
    if (s.is_terminal_success || s.is_terminal_fail) {
      can_finish.insert(s.id);
      tq.push(s.id);
    }
  }
  while (!tq.empty()) {
    const std::string curr = tq.front();
    tq.pop();
    for (const auto& prev : reverse_adj[curr]) {
      if (can_finish.insert(prev).second) {
        tq.push(prev);
      }
    }
  }
  if (can_finish.size() != stages.size()) {
    report.has_dead_end_softlock = true;
    report.error_message = "Quest graph has a non-terminal dead-end (soft-lock).";
    return report;
  }

  report.valid = true;
  return report;
}

} // namespace droj::core::quests
