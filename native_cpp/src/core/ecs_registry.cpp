#include "droj/core/ecs_registry.hpp"

namespace droj::core::ecs {

EntityId Registry::create() {
    std::uint32_t idx = 0;
    if (!_free_indices.empty()) {
        idx = _free_indices.back();
        _free_indices.pop_back();
    } else {
        idx = static_cast<std::uint32_t>(_generations.size());
        _generations.push_back(1u);
    }
    ++_alive_count;
    return EntityId::make(idx, _generations[idx]);
}

void Registry::destroy(EntityId id) {
    if (!is_alive(id)) {
        return;
    }

    for (auto& [_, storage] : _storages) {
        storage->remove(id);
    }

    const std::uint32_t idx = id.index();
    _generations[idx] = (_generations[idx] + 1u) & EntityId::GEN_MASK;
    if (_generations[idx] == 0u) {
        _generations[idx] = 1u;
    }
    _free_indices.push_back(idx);
    if (_alive_count > 0) {
        --_alive_count;
    }
}

bool Registry::is_alive(EntityId id) const noexcept {
    if (!id.is_valid()) return false;
    const std::uint32_t idx = id.index();
    if (idx >= _generations.size()) return false;
    return _generations[idx] == id.generation();
}

void Registry::defer(std::function<void(Registry&)> cmd) {
    if (cmd) {
        _deferred_commands.push_back(std::move(cmd));
    }
}

void Registry::flush_deferred() {
    auto pending = std::move(_deferred_commands);
    _deferred_commands.clear();
    for (auto& cmd : pending) {
        cmd(*this);
    }
}

void Registry::clear() {
    for (auto& [_, storage] : _storages) {
        storage->clear();
    }
    _generations.clear();
    _free_indices.clear();
    _deferred_commands.clear();
    _alive_count = 0;
}

} // namespace droj::core::ecs
