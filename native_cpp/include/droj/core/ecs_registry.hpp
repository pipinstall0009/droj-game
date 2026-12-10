#pragma once

#include <cstdint>
#include <vector>
#include <memory>
#include <typeindex>
#include <unordered_map>
#include <functional>
#include <cassert>
#include <tuple>
#include <limits>

namespace droj::core::ecs {

/// 32-битный идентификатор сущности с 20-битным индексом и 12-битным поколением (generation).
struct EntityId {
    static constexpr std::uint32_t INDEX_BITS = 20u;
    static constexpr std::uint32_t INDEX_MASK = (1u << INDEX_BITS) - 1u;
    static constexpr std::uint32_t GEN_MASK = (1u << 12u) - 1u;
    static constexpr std::uint32_t INVALID_RAW = std::numeric_limits<std::uint32_t>::max();

    std::uint32_t raw{INVALID_RAW};

    [[nodiscard]] constexpr bool is_valid() const noexcept { return raw != INVALID_RAW; }
    [[nodiscard]] constexpr std::uint32_t index() const noexcept { return raw & INDEX_MASK; }
    [[nodiscard]] constexpr std::uint32_t generation() const noexcept { return (raw >> INDEX_BITS) & GEN_MASK; }

    [[nodiscard]] static constexpr EntityId make(std::uint32_t index, std::uint32_t gen) noexcept {
        return EntityId{((gen & GEN_MASK) << INDEX_BITS) | (index & INDEX_MASK)};
    }

    constexpr bool operator==(const EntityId& other) const noexcept = default;
    constexpr bool operator!=(const EntityId& other) const noexcept = default;
};

struct ISparseStorage {
    virtual ~ISparseStorage() = default;
    virtual bool has(EntityId id) const noexcept = 0;
    virtual void remove(EntityId id) = 0;
    virtual std::size_t size() const noexcept = 0;
    virtual const std::vector<EntityId>& dense_entities() const noexcept = 0;
    virtual void clear() = 0;
};

/// Плотно упакованное разреженное множество (Sparse Set) для кэш-дружественного хранения компонентов.
template <typename T>
class SparseSet final : public ISparseStorage {
public:
    static constexpr std::uint32_t INVALID_POS = std::numeric_limits<std::uint32_t>::max();

    template <typename... Args>
    T& emplace(EntityId id, Args&&... args) {
        const std::uint32_t idx = id.index();
        if (idx >= _sparse.size()) {
            _sparse.resize(static_cast<std::size_t>(idx) + 1u, INVALID_POS);
        }

        const std::uint32_t existing = _sparse[idx];
        if (existing != INVALID_POS && _dense_entities[existing] == id) {
            _dense_data[existing] = T(std::forward<Args>(args)...);
            return _dense_data[existing];
        }

        const auto dense_pos = static_cast<std::uint32_t>(_dense_entities.size());
        _sparse[idx] = dense_pos;
        _dense_entities.push_back(id);
        _dense_data.emplace_back(std::forward<Args>(args)...);
        return _dense_data.back();
    }

    [[nodiscard]] bool has(EntityId id) const noexcept override {
        const std::uint32_t idx = id.index();
        if (idx >= _sparse.size()) return false;
        const std::uint32_t pos = _sparse[idx];
        return pos != INVALID_POS && pos < _dense_entities.size() && _dense_entities[pos] == id;
    }

    [[nodiscard]] T* try_get(EntityId id) noexcept {
        if (!has(id)) return nullptr;
        return &_dense_data[_sparse[id.index()]];
    }

    [[nodiscard]] const T* try_get(EntityId id) const noexcept {
        if (!has(id)) return nullptr;
        return &_dense_data[_sparse[id.index()]];
    }

    void remove(EntityId id) override {
        if (!has(id)) return;
        const std::uint32_t idx = id.index();
        const std::uint32_t pos = _sparse[idx];
        const std::uint32_t last_pos = static_cast<std::uint32_t>(_dense_entities.size() - 1u);

        if (pos != last_pos) {
            const EntityId moved_entity = _dense_entities[last_pos];
            _dense_entities[pos] = moved_entity;
            _dense_data[pos] = std::move(_dense_data[last_pos]);
            _sparse[moved_entity.index()] = pos;
        }

        _dense_entities.pop_back();
        _dense_data.pop_back();
        _sparse[idx] = INVALID_POS;
    }

    [[nodiscard]] std::size_t size() const noexcept override { return _dense_entities.size(); }
    [[nodiscard]] const std::vector<EntityId>& dense_entities() const noexcept override { return _dense_entities; }
    [[nodiscard]] std::vector<T>& dense_data() noexcept { return _dense_data; }

    void clear() override {
        _sparse.clear();
        _dense_entities.clear();
        _dense_data.clear();
    }

private:
    std::vector<std::uint32_t> _sparse;
    std::vector<EntityId> _dense_entities;
    std::vector<T> _dense_data;
};

/// Основной реестр ECS с переиспользованием индексов по поколениям и отложенными командами.
class Registry {
public:
    EntityId create();
    void destroy(EntityId id);
    [[nodiscard]] bool is_alive(EntityId id) const noexcept;
    [[nodiscard]] std::size_t alive_count() const noexcept { return _alive_count; }

    template <typename T, typename... Args>
    T& add(EntityId id, Args&&... args) {
        assert(is_alive(id) && "Cannot add component to dead EntityId");
        return get_or_create_storage<T>().emplace(id, std::forward<Args>(args)...);
    }

    template <typename T>
    void remove(EntityId id) {
        if (auto* store = find_storage<T>()) {
            store->remove(id);
        }
    }

    template <typename T>
    [[nodiscard]] bool has(EntityId id) const noexcept {
        if (!is_alive(id)) return false;
        const auto* store = find_storage<T>();
        return store != nullptr && store->has(id);
    }

    template <typename T>
    [[nodiscard]] T* get(EntityId id) noexcept {
        if (!is_alive(id)) return nullptr;
        auto* store = find_storage<T>();
        return store != nullptr ? store->try_get(id) : nullptr;
    }

    template <typename T>
    [[nodiscard]] const T* get(EntityId id) const noexcept {
        if (!is_alive(id)) return nullptr;
        const auto* store = find_storage<T>();
        return store != nullptr ? store->try_get(id) : nullptr;
    }

    /// Итерация по всем живым сущностям, обладающим полным набором компонентов (Components...).
    template <typename Primary, typename... Rest, typename Func>
    void view(Func&& callback) {
        auto* primary_store = find_storage<Primary>();
        if (!primary_store || primary_store->size() == 0) return;

        const auto& entities = primary_store->dense_entities();
        auto& primary_data = primary_store->dense_data();

        for (std::size_t i = 0; i < entities.size(); ++i) {
            const EntityId id = entities[i];
            if (!is_alive(id)) continue;
            if ((has<Rest>(id) && ...)) {
                callback(id, primary_data[i], *get<Rest>(id)...);
            }
        }
    }

    void defer(std::function<void(Registry&)> cmd);
    void flush_deferred();
    void clear();

private:
    template <typename T>
    SparseSet<T>& get_or_create_storage() {
        const std::type_index key(typeid(T));
        auto it = _storages.find(key);
        if (it == _storages.end()) {
            auto ptr = std::make_unique<SparseSet<T>>();
            auto* raw_ptr = ptr.get();
            _storages.emplace(key, std::move(ptr));
            return *raw_ptr;
        }
        return *static_cast<SparseSet<T>*>(it->second.get());
    }

    template <typename T>
    SparseSet<T>* find_storage() noexcept {
        const auto it = _storages.find(std::type_index(typeid(T)));
        return it != _storages.end() ? static_cast<SparseSet<T>*>(it->second.get()) : nullptr;
    }

    template <typename T>
    const SparseSet<T>* find_storage() const noexcept {
        const auto it = _storages.find(std::type_index(typeid(T)));
        return it != _storages.end() ? static_cast<const SparseSet<T>*>(it->second.get()) : nullptr;
    }

    std::vector<std::uint32_t> _generations;
    std::vector<std::uint32_t> _free_indices;
    std::size_t _alive_count{0};
    std::unordered_map<std::type_index, std::unique_ptr<ISparseStorage>> _storages;
    std::vector<std::function<void(Registry&)>> _deferred_commands;
};

} // namespace droj::core::ecs
