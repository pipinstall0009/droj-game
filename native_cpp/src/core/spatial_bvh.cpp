#include "droj/core/spatial_bvh.hpp"

#include <algorithm>
#include <cmath>

namespace droj::core::spatial {

bool Aabb3f::intersects(const Aabb3f& other) const noexcept {
    return (min.x <= other.max.x && max.x >= other.min.x) &&
           (min.y <= other.max.y && max.y >= other.min.y) &&
           (min.z <= other.max.z && max.z >= other.min.z);
}

bool Aabb3f::intersects_sphere(Vec3f center, float radius) const noexcept {
    const float cx = std::clamp(center.x, min.x, max.x);
    const float cy = std::clamp(center.y, min.y, max.y);
    const float cz = std::clamp(center.z, min.z, max.z);

    const float dx = center.x - cx;
    const float dy = center.y - cy;
    const float dz = center.z - cz;
    return (dx * dx + dy * dy + dz * dz) <= (radius * radius);
}

float Aabb3f::surface_area() const noexcept {
    const float dx = std::max(0.0f, max.x - min.x);
    const float dy = std::max(0.0f, max.y - min.y);
    const float dz = std::max(0.0f, max.z - min.z);
    return 2.0f * (dx * dy + dy * dz + dz * dx);
}

Aabb3f Aabb3f::merge(const Aabb3f& a, const Aabb3f& b) noexcept {
    return Aabb3f{
        Vec3f{std::min(a.min.x, b.min.x), std::min(a.min.y, b.min.y), std::min(a.min.z, b.min.z)},
        Vec3f{std::max(a.max.x, b.max.x), std::max(a.max.y, b.max.y), std::max(a.max.z, b.max.z)}
    };
}

int DynamicBvh::allocate_node() {
    if (!_free_list.empty()) {
        const int id = _free_list.back();
        _free_list.pop_back();
        _nodes[id] = Node{};
        _nodes[id].active = true;
        return id;
    }
    const int id = static_cast<int>(_nodes.size());
    _nodes.push_back(Node{});
    _nodes[id].active = true;
    return id;
}

void DynamicBvh::free_node(int node_id) {
    if (node_id < 0 || node_id >= static_cast<int>(_nodes.size())) return;
    _nodes[node_id].active = false;
    _nodes[node_id].parent = NULL_NODE;
    _nodes[node_id].left = NULL_NODE;
    _nodes[node_id].right = NULL_NODE;
    _free_list.push_back(node_id);
}

int DynamicBvh::insert(std::uint32_t entity_id, const Aabb3f& bounds) {
    const int leaf_id = allocate_node();
    _nodes[leaf_id].aabb = bounds;
    _nodes[leaf_id].entity_id = entity_id;
    _nodes[leaf_id].is_leaf = true;
    ++_leaf_count;
    insert_leaf(leaf_id);
    return leaf_id;
}

void DynamicBvh::remove(int node_id) {
    if (node_id < 0 || node_id >= static_cast<int>(_nodes.size())) return;
    if (!_nodes[node_id].active || !_nodes[node_id].is_leaf) return;
    remove_leaf(node_id);
    free_node(node_id);
    if (_leaf_count > 0) --_leaf_count;
}

bool DynamicBvh::update(int node_id, const Aabb3f& new_bounds) {
    if (node_id < 0 || node_id >= static_cast<int>(_nodes.size())) return false;
    if (!_nodes[node_id].active || !_nodes[node_id].is_leaf) return false;
    remove_leaf(node_id);
    _nodes[node_id].aabb = new_bounds;
    insert_leaf(node_id);
    return true;
}

void DynamicBvh::clear() {
    _nodes.clear();
    _free_list.clear();
    _root = NULL_NODE;
    _leaf_count = 0;
}

void DynamicBvh::insert_leaf(int leaf_id) {
    if (_root == NULL_NODE) {
        _root = leaf_id;
        _nodes[_root].parent = NULL_NODE;
        return;
    }

    const Aabb3f leaf_aabb = _nodes[leaf_id].aabb;
    int cur = _root;
    while (!_nodes[cur].is_leaf) {
        const int left = _nodes[cur].left;
        const int right = _nodes[cur].right;

        const float area = _nodes[cur].aabb.surface_area();
        const Aabb3f combined = Aabb3f::merge(_nodes[cur].aabb, leaf_aabb);
        const float combined_area = combined.surface_area();
        const float cost_parent = 2.0f * combined_area;
        const float inheritance_cost = 2.0f * (combined_area - area);

        auto child_cost = [&](int child) -> float {
            const Aabb3f merged = Aabb3f::merge(leaf_aabb, _nodes[child].aabb);
            if (_nodes[child].is_leaf) {
                return merged.surface_area() + inheritance_cost;
            }
            return (merged.surface_area() - _nodes[child].aabb.surface_area()) + inheritance_cost;
        };

        const float cost_left = child_cost(left);
        const float cost_right = child_cost(right);
        if (cost_parent < cost_left && cost_parent < cost_right) {
            break;
        }
        cur = (cost_left < cost_right) ? left : right;
    }

    const int old_parent = _nodes[cur].parent;
    const int new_parent = allocate_node();
    _nodes[new_parent].parent = old_parent;
    _nodes[new_parent].aabb = Aabb3f::merge(leaf_aabb, _nodes[cur].aabb);
    _nodes[new_parent].is_leaf = false;
    _nodes[new_parent].left = cur;
    _nodes[new_parent].right = leaf_id;

    _nodes[cur].parent = new_parent;
    _nodes[leaf_id].parent = new_parent;

    if (old_parent != NULL_NODE) {
        if (_nodes[old_parent].left == cur) _nodes[old_parent].left = new_parent;
        else _nodes[old_parent].right = new_parent;
    } else {
        _root = new_parent;
    }

    refit_ancestors(new_parent);
}

void DynamicBvh::remove_leaf(int leaf_id) {
    if (leaf_id == _root) {
        _root = NULL_NODE;
        return;
    }

    const int parent = _nodes[leaf_id].parent;
    const int grand_parent = _nodes[parent].parent;
    const int sibling = (_nodes[parent].left == leaf_id) ? _nodes[parent].right : _nodes[parent].left;

    if (grand_parent != NULL_NODE) {
        if (_nodes[grand_parent].left == parent) _nodes[grand_parent].left = sibling;
        else _nodes[grand_parent].right = sibling;
        _nodes[sibling].parent = grand_parent;
        free_node(parent);
        refit_ancestors(grand_parent);
    } else {
        _root = sibling;
        _nodes[sibling].parent = NULL_NODE;
        free_node(parent);
    }
}

void DynamicBvh::refit_ancestors(int node_id) {
    int cur = node_id;
    while (cur != NULL_NODE) {
        const int left = _nodes[cur].left;
        const int right = _nodes[cur].right;
        if (left != NULL_NODE && right != NULL_NODE) {
            _nodes[cur].aabb = Aabb3f::merge(_nodes[left].aabb, _nodes[right].aabb);
        }
        cur = _nodes[cur].parent;
    }
}

void DynamicBvh::query_aabb(const Aabb3f& area, std::vector<std::uint32_t>& out_entities) const {
    out_entities.clear();
    if (_root == NULL_NODE) return;

    std::vector<int> stack;
    stack.reserve(64);
    stack.push_back(_root);

    while (!stack.empty()) {
        const int id = stack.back();
        stack.pop_back();
        if (id == NULL_NODE || !_nodes[id].active) continue;
        if (!_nodes[id].aabb.intersects(area)) continue;

        if (_nodes[id].is_leaf) {
            out_entities.push_back(_nodes[id].entity_id);
        } else {
            stack.push_back(_nodes[id].left);
            stack.push_back(_nodes[id].right);
        }
    }
}

void DynamicBvh::query_sphere(Vec3f center, float radius, std::vector<std::uint32_t>& out_entities) const {
    out_entities.clear();
    if (_root == NULL_NODE) return;

    std::vector<int> stack;
    stack.reserve(64);
    stack.push_back(_root);

    while (!stack.empty()) {
        const int id = stack.back();
        stack.pop_back();
        if (id == NULL_NODE || !_nodes[id].active) continue;
        if (!_nodes[id].aabb.intersects_sphere(center, radius)) continue;

        if (_nodes[id].is_leaf) {
            out_entities.push_back(_nodes[id].entity_id);
        } else {
            stack.push_back(_nodes[id].left);
            stack.push_back(_nodes[id].right);
        }
    }
}

SpatialHashGrid::SpatialHashGrid(float cell_size)
    : _cell_size(std::max(0.5f, cell_size)) {}

void SpatialHashGrid::clear() {
    _cells.clear();
    _positions.clear();
}

std::int64_t SpatialHashGrid::hash_cell(int cx, int cz) const noexcept {
    return (static_cast<std::int64_t>(cx) << 32) ^ static_cast<std::uint32_t>(cz);
}

void SpatialHashGrid::insert(std::uint32_t entity_id, Vec3f pos) {
    const int cx = static_cast<int>(std::floor(pos.x / _cell_size));
    const int cz = static_cast<int>(std::floor(pos.z / _cell_size));
    _cells[hash_cell(cx, cz)].push_back(Entry{entity_id, pos});
    _positions[entity_id] = pos;
}

void SpatialHashGrid::query_radius(Vec3f center, float radius, std::vector<std::uint32_t>& out_entities) const {
    out_entities.clear();
    const float r_sq = radius * radius;
    const int min_cx = static_cast<int>(std::floor((center.x - radius) / _cell_size));
    const int max_cx = static_cast<int>(std::floor((center.x + radius) / _cell_size));
    const int min_cz = static_cast<int>(std::floor((center.z - radius) / _cell_size));
    const int max_cz = static_cast<int>(std::floor((center.z + radius) / _cell_size));

    for (int cz = min_cz; cz <= max_cz; ++cz) {
        for (int cx = min_cx; cx <= max_cx; ++cx) {
            const auto it = _cells.find(hash_cell(cx, cz));
            if (it == _cells.end()) continue;
            for (const Entry& e : it->second) {
                const float dx = e.pos.x - center.x;
                const float dy = e.pos.y - center.y;
                const float dz = e.pos.z - center.z;
                if ((dx * dx + dy * dy + dz * dz) <= r_sq) {
                    out_entities.push_back(e.entity_id);
                }
            }
        }
    }
}

} // namespace droj::core::spatial
