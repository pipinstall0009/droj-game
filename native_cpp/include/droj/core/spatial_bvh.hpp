#pragma once

#include <cstdint>
#include <unordered_map>
#include <vector>

namespace droj::core::spatial {

struct Vec3f {
    float x{0.0f};
    float y{0.0f};
    float z{0.0f};
};

struct Aabb3f {
    Vec3f min{0.0f, 0.0f, 0.0f};
    Vec3f max{0.0f, 0.0f, 0.0f};

    [[nodiscard]] bool intersects(const Aabb3f& other) const noexcept;
    [[nodiscard]] bool intersects_sphere(Vec3f center, float radius) const noexcept;
    [[nodiscard]] float surface_area() const noexcept;
    [[nodiscard]] static Aabb3f merge(const Aabb3f& a, const Aabb3f& b) noexcept;
};

/// Динамическое дерево AABB BVH с эвристикой площади поверхности (SAH) для широкой фазы коллизий.
class DynamicBvh {
public:
    static constexpr int NULL_NODE = -1;

    int insert(std::uint32_t entity_id, const Aabb3f& bounds);
    void remove(int node_id);
    bool update(int node_id, const Aabb3f& new_bounds);
    void clear();

    void query_aabb(const Aabb3f& area, std::vector<std::uint32_t>& out_entities) const;
    void query_sphere(Vec3f center, float radius, std::vector<std::uint32_t>& out_entities) const;
    [[nodiscard]] std::size_t active_leaf_count() const noexcept { return _leaf_count; }

private:
    struct Node {
        Aabb3f aabb;
        std::uint32_t entity_id{0};
        int parent{NULL_NODE};
        int left{NULL_NODE};
        int right{NULL_NODE};
        bool is_leaf{false};
        bool active{false};
    };

    int allocate_node();
    void free_node(int node_id);
    void insert_leaf(int leaf_id);
    void remove_leaf(int leaf_id);
    void refit_ancestors(int node_id);

    std::vector<Node> _nodes;
    std::vector<int> _free_list;
    int _root{NULL_NODE};
    std::size_t _leaf_count{0};
};

/// Пространственная хэш-сетка O(1) для мгновенных радиусных запросов (хитбоксы, ауры костров, лут).
class SpatialHashGrid {
public:
    explicit SpatialHashGrid(float cell_size = 4.0f);

    void clear();
    void insert(std::uint32_t entity_id, Vec3f pos);
    void query_radius(Vec3f center, float radius, std::vector<std::uint32_t>& out_entities) const;
    [[nodiscard]] std::size_t entity_count() const noexcept { return _positions.size(); }

private:
    struct Entry {
        std::uint32_t entity_id;
        Vec3f pos;
    };

    [[nodiscard]] std::int64_t hash_cell(int cx, int cz) const noexcept;

    float _cell_size{4.0f};
    std::unordered_map<std::int64_t, std::vector<Entry>> _cells;
    std::unordered_map<std::uint32_t, Vec3f> _positions;
};

} // namespace droj::core::spatial
