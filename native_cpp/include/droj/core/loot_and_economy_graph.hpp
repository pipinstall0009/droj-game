#pragma once

#include <cstdint>
#include <string>
#include <vector>

namespace droj::core::economy {

struct LootEntry {
    std::uint32_t item_id{0};
    float weight{1.0f};
    std::uint8_t rarity{0}; // 0=Common, 1=Rare, 2=Epic, 3=Mythic
};

/// O(1) сэмплер таблицы лута методом Уокера-Воуза (Vose's Alias Method) + защита от невезения (Pity Timer).
class VoseAliasLootSampler {
public:
    void build(const std::vector<LootEntry>& entries);
    [[nodiscard]] LootEntry sample(std::uint64_t rng_seed, std::uint32_t& in_out_pity_counter, std::uint32_t pity_threshold = 12u) const;
    [[nodiscard]] std::size_t entry_count() const noexcept { return _entries.size(); }

private:
    std::vector<LootEntry> _entries;
    std::vector<float> _prob;
    std::vector<std::size_t> _alias;
};

struct CraftRecipeNode {
    std::uint32_t item_id{0};
    std::string name;
    std::vector<std::uint32_t> dependencies;
    float base_value{10.0f};
};

/// Граф рецептов крафта и экономики: топологическая сортировка, поиск циклов и расчёт себестоимости.
class CraftingDependencyGraph {
public:
    void clear();
    void add_recipe(CraftRecipeNode node);

    [[nodiscard]] bool topological_sort(std::vector<std::uint32_t>& out_order) const;
    [[nodiscard]] float compute_merchant_price(float base_price, float supply_ratio, float player_reputation) const noexcept;

private:
    std::vector<CraftRecipeNode> _nodes;
};

} // namespace droj::core::economy
