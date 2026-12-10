#include "droj/core/loot_and_economy_graph.hpp"

#include <algorithm>
#include <numeric>
#include <queue>
#include <unordered_map>

namespace droj::core::economy {

void VoseAliasLootSampler::build(const std::vector<LootEntry>& entries) {
    _entries = entries;
    _prob.clear();
    _alias.clear();
    if (_entries.empty()) return;

    const std::size_t n = _entries.size();
    _prob.resize(n, 1.0f);
    _alias.resize(n, 0u);

    double total_weight = 0.0;
    for (const auto& e : _entries) {
        total_weight += std::max(0.0001f, e.weight);
    }

    std::vector<float> scaled(n);
    std::vector<std::size_t> small_stack;
    std::vector<std::size_t> large_stack;

    for (std::size_t i = 0; i < n; ++i) {
        scaled[i] = static_cast<float>((std::max(0.0001f, _entries[i].weight) / total_weight) * static_cast<double>(n));
        if (scaled[i] < 1.0f) small_stack.push_back(i);
        else large_stack.push_back(i);
    }

    while (!small_stack.empty() && !large_stack.empty()) {
        const std::size_t less = small_stack.back();
        small_stack.pop_back();
        const std::size_t more = large_stack.back();
        large_stack.pop_back();

        _prob[less] = scaled[less];
        _alias[less] = more;
        scaled[more] = (scaled[more] + scaled[less]) - 1.0f;

        if (scaled[more] < 1.0f) small_stack.push_back(more);
        else large_stack.push_back(more);
    }

    while (!large_stack.empty()) {
        _prob[large_stack.back()] = 1.0f;
        large_stack.pop_back();
    }
    while (!small_stack.empty()) {
        _prob[small_stack.back()] = 1.0f;
        small_stack.pop_back();
    }
}

LootEntry VoseAliasLootSampler::sample(
    std::uint64_t rng_seed,
    std::uint32_t& in_out_pity_counter,
    std::uint32_t pity_threshold) const {
    if (_entries.empty()) return LootEntry{};

    if (in_out_pity_counter >= pity_threshold) {
        for (const auto& e : _entries) {
            if (e.rarity >= 2u) {
                in_out_pity_counter = 0u;
                return e;
            }
        }
    }

    std::uint64_t x = rng_seed ^ 0x9e3779b97f4a7c15ULL;
    x ^= x >> 12;
    x ^= x << 25;
    x ^= x >> 27;
    const std::uint64_t h1 = x * 0x2545F4914F6CDD1DULL;
    const std::uint64_t h2 = (x ^ 0xA5A5A5A5A5A5A5A5ULL) * 0x2545F4914F6CDD1DULL;

    const std::size_t col = static_cast<std::size_t>(h1 % _entries.size());
    const float coin = static_cast<float>(h2 & 0xFFFFFFu) / static_cast<float>(0x1000000u);
    const std::size_t chosen = (coin < _prob[col]) ? col : _alias[col];

    const LootEntry& result = _entries[chosen];
    if (result.rarity >= 2u) in_out_pity_counter = 0u;
    else ++in_out_pity_counter;
    return result;
}

void CraftingDependencyGraph::clear() {
    _nodes.clear();
}

void CraftingDependencyGraph::add_recipe(CraftRecipeNode node) {
    _nodes.push_back(std::move(node));
}

bool CraftingDependencyGraph::topological_sort(std::vector<std::uint32_t>& out_order) const {
    out_order.clear();
    if (_nodes.empty()) return true;

    std::unordered_map<std::uint32_t, std::size_t> id_to_idx;
    for (std::size_t i = 0; i < _nodes.size(); ++i) {
        id_to_idx[_nodes[i].item_id] = i;
    }

    std::vector<int> in_degree(_nodes.size(), 0);
    std::vector<std::vector<std::size_t>> adj(_nodes.size());

    for (std::size_t i = 0; i < _nodes.size(); ++i) {
        for (std::uint32_t dep_id : _nodes[i].dependencies) {
            auto it = id_to_idx.find(dep_id);
            if (it != id_to_idx.end()) {
                adj[it->second].push_back(i);
                ++in_degree[i];
            }
        }
    }

    std::queue<std::size_t> q;
    for (std::size_t i = 0; i < _nodes.size(); ++i) {
        if (in_degree[i] == 0) q.push(i);
    }

    while (!q.empty()) {
        const std::size_t u = q.front();
        q.pop();
        out_order.push_back(_nodes[u].item_id);

        for (std::size_t v : adj[u]) {
            if (--in_degree[v] == 0) {
                q.push(v);
            }
        }
    }

    return out_order.size() == _nodes.size();
}

float CraftingDependencyGraph::compute_merchant_price(
    float base_price,
    float supply_ratio,
    float player_reputation) const noexcept {
    const float scarcity_mult = std::clamp(1.6f - supply_ratio * 0.8f, 0.6f, 2.2f);
    const float rep_discount = 1.0f - std::clamp(player_reputation, -0.5f, 1.0f) * 0.25f;
    return std::max(1.0f, base_price * scarcity_mult * rep_discount);
}

} // namespace droj::core::economy
