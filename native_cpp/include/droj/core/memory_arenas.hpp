#pragma once

#include <cstddef>
#include <cstdint>
#include <new>
#include <vector>
#include <cassert>
#include <type_traits>

namespace droj::core::memory {

/// Линейный покадровый аллокатор (Bump-Pointer Frame Arena) с выравниванием и мгновенным сбросом.
class FrameArena {
public:
    explicit FrameArena(std::size_t capacity_bytes);

    FrameArena(const FrameArena&) = delete;
    FrameArena& operator=(const FrameArena&) = delete;

    [[nodiscard]] void* allocate(std::size_t bytes, std::size_t alignment = alignof(std::max_align_t)) noexcept;

    template <typename T, typename... Args>
    [[nodiscard]] T* construct(Args&&... args) {
        void* mem = allocate(sizeof(T), alignof(T));
        if (!mem) return nullptr;
        return new (mem) T(std::forward<Args>(args)...);
    }

    void reset() noexcept { _offset = 0; }
    [[nodiscard]] std::size_t save_marker() const noexcept { return _offset; }
    void restore_marker(std::size_t marker) noexcept;

    [[nodiscard]] std::size_t used_bytes() const noexcept { return _offset; }
    [[nodiscard]] std::size_t capacity_bytes() const noexcept { return _buffer.size(); }
    [[nodiscard]] std::size_t high_water_mark() const noexcept { return _high_water; }

private:
    std::vector<std::byte> _buffer;
    std::size_t _offset{0};
    std::size_t _high_water{0};
};

/// RAII-маркер временного отката арены (Scratch Scope).
class ScopedArenaMarker {
public:
    explicit ScopedArenaMarker(FrameArena& arena) noexcept
        : _arena(arena), _marker(arena.save_marker()) {}

    ~ScopedArenaMarker() { _arena.restore_marker(_marker); }

    ScopedArenaMarker(const ScopedArenaMarker&) = delete;
    ScopedArenaMarker& operator=(const ScopedArenaMarker&) = delete;

private:
    FrameArena& _arena;
    std::size_t _marker;
};

/// Пул фиксированных блоков со списком свободных слотов (Free-List Slab Allocator) без фрагментации.
template <typename T>
class FixedBlockPool {
public:
    explicit FixedBlockPool(std::size_t capacity)
        : _capacity(capacity > 0 ? capacity : 64u),
          _storage(_capacity * sizeof(Slot)) {
        _free_head = 0;
        for (std::size_t i = 0; i < _capacity; ++i) {
            Slot* slot = slot_at(i);
            slot->next_free = (i + 1u < _capacity) ? (i + 1u) : INVALID_INDEX;
        }
    }

    ~FixedBlockPool() {
        static_assert(std::is_destructible_v<T>);
    }

    template <typename... Args>
    [[nodiscard]] T* acquire(Args&&... args) {
        if (_free_head == INVALID_INDEX) {
            return nullptr;
        }
        const std::size_t idx = _free_head;
        Slot* slot = slot_at(idx);
        _free_head = slot->next_free;
        ++_active_count;
        return new (&slot->data) T(std::forward<Args>(args)...);
    }

    void release(T* ptr) {
        if (!ptr) return;
        const auto* base = reinterpret_cast<const std::byte*>(_storage.data());
        const auto* target = reinterpret_cast<const std::byte*>(ptr);
        const std::ptrdiff_t diff = target - base;
        assert(diff >= 0 && static_cast<std::size_t>(diff) < _storage.size());
        const std::size_t idx = static_cast<std::size_t>(diff) / sizeof(Slot);

        ptr->~T();
        Slot* slot = slot_at(idx);
        slot->next_free = _free_head;
        _free_head = idx;
        if (_active_count > 0) --_active_count;
    }

    [[nodiscard]] std::size_t active_count() const noexcept { return _active_count; }
    [[nodiscard]] std::size_t capacity() const noexcept { return _capacity; }

private:
    static constexpr std::size_t INVALID_INDEX = ~std::size_t{0};

    union Slot {
        alignas(T) std::byte data[sizeof(T)];
        std::size_t next_free;
    };

    Slot* slot_at(std::size_t idx) noexcept {
        return reinterpret_cast<Slot*>(_storage.data() + idx * sizeof(Slot));
    }

    std::size_t _capacity;
    std::vector<std::byte> _storage;
    std::size_t _free_head{INVALID_INDEX};
    std::size_t _active_count{0};
};

} // namespace droj::core::memory
