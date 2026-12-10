#include "droj/core/memory_arenas.hpp"

#include <algorithm>

namespace droj::core::memory {

FrameArena::FrameArena(std::size_t capacity_bytes)
    : _buffer(capacity_bytes > 0 ? capacity_bytes : 4096u) {}

void* FrameArena::allocate(std::size_t bytes, std::size_t alignment) noexcept {
    if (bytes == 0) bytes = 1u;
    const std::size_t align = alignment > 0 ? alignment : 1u;
    const std::uintptr_t base_addr = reinterpret_cast<std::uintptr_t>(_buffer.data());
    const std::uintptr_t current_addr = base_addr + _offset;
    const std::uintptr_t aligned_addr = (current_addr + (align - 1u)) & ~(align - 1u);
    const std::size_t new_offset = static_cast<std::size_t>(aligned_addr - base_addr) + bytes;

    if (new_offset > _buffer.size()) {
        return nullptr;
    }

    _offset = new_offset;
    _high_water = std::max(_high_water, _offset);
    return reinterpret_cast<void*>(aligned_addr);
}

void FrameArena::restore_marker(std::size_t marker) noexcept {
    if (marker <= _offset) {
        _offset = marker;
    }
}

} // namespace droj::core::memory
