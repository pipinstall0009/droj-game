#include "droj/core/telemetry_replay.hpp"

#include <algorithm>
#include <cstring>

namespace droj::core::telemetry {

TelemetryAndReplayRecorder::TelemetryAndReplayRecorder(std::size_t ring_capacity)
    : _ring_capacity(std::max<std::size_t>(16u, ring_capacity)),
      _ring(_ring_capacity) {}

void TelemetryAndReplayRecorder::push_frame_sample(const FrameBudgetSample& sample) {
    _ring[_ring_write_pos] = sample;
    _ring_write_pos = (_ring_write_pos + 1u) % _ring_capacity;
    if (_ring_filled < _ring_capacity) {
        ++_ring_filled;
    }
}

PercentileReport TelemetryAndReplayRecorder::compute_percentiles() const {
    PercentileReport report;
    if (_ring_filled == 0) return report;

    std::vector<float> totals;
    totals.reserve(_ring_filled);
    for (std::size_t i = 0; i < _ring_filled; ++i) {
        totals.push_back(_ring[i].total_ms);
    }
    std::sort(totals.begin(), totals.end());

    auto at_pct = [&totals](float pct) -> float {
        const std::size_t idx = std::min(
            totals.size() - 1u,
            static_cast<std::size_t>(pct * static_cast<float>(totals.size() - 1u))
        );
        return totals[idx];
    };

    report.sample_count = totals.size();
    report.p50_ms = at_pct(0.50f);
    report.p95_ms = at_pct(0.95f);
    report.p99_ms = at_pct(0.99f);
    report.max_ms = totals.back();
    return report;
}

void TelemetryAndReplayRecorder::record_input(const ReplayInputFrame& frame) {
    _replay_frames.push_back(frame);
}

void TelemetryAndReplayRecorder::clear_replay() {
    _replay_frames.clear();
}

std::uint32_t TelemetryAndReplayRecorder::crc32_update(std::uint32_t crc, const std::uint8_t* data, std::size_t len) noexcept {
    std::uint32_t c = ~crc;
    for (std::size_t i = 0; i < len; ++i) {
        c ^= data[i];
        for (int b = 0; b < 8; ++b) {
            const std::uint32_t mask = (c & 1u) ? 0xEDB88320u : 0u;
            c = (c >> 1u) ^ mask;
        }
    }
    return ~c;
}

std::uint32_t TelemetryAndReplayRecorder::compute_replay_crc32() const noexcept {
    if (_replay_frames.empty()) return 0u;
    const auto* raw = reinterpret_cast<const std::uint8_t*>(_replay_frames.data());
    return crc32_update(0u, raw, _replay_frames.size() * sizeof(ReplayInputFrame));
}

std::vector<std::uint8_t> TelemetryAndReplayRecorder::serialize_replay_binary() const {
    const std::uint32_t magic = 0x44524F4Au; // 'DROJ'
    const std::uint32_t count = static_cast<std::uint32_t>(_replay_frames.size());
    const std::uint32_t crc = compute_replay_crc32();

    const std::size_t header_bytes = sizeof(std::uint32_t) * 3u;
    const std::size_t payload_bytes = count * sizeof(ReplayInputFrame);
    std::vector<std::uint8_t> out(header_bytes + payload_bytes);

    std::memcpy(out.data(), &magic, sizeof(magic));
    std::memcpy(out.data() + 4, &count, sizeof(count));
    std::memcpy(out.data() + 8, &crc, sizeof(crc));
    if (payload_bytes > 0) {
        std::memcpy(out.data() + header_bytes, _replay_frames.data(), payload_bytes);
    }
    return out;
}

bool TelemetryAndReplayRecorder::deserialize_replay_binary(const std::vector<std::uint8_t>& bytes) {
    const std::size_t header_bytes = sizeof(std::uint32_t) * 3u;
    if (bytes.size() < header_bytes) return false;

    std::uint32_t magic = 0;
    std::uint32_t count = 0;
    std::uint32_t expected_crc = 0;
    std::memcpy(&magic, bytes.data(), sizeof(magic));
    std::memcpy(&count, bytes.data() + 4, sizeof(count));
    std::memcpy(&expected_crc, bytes.data() + 8, sizeof(expected_crc));

    if (magic != 0x44524F4Au) return false;
    const std::size_t payload_bytes = static_cast<std::size_t>(count) * sizeof(ReplayInputFrame);
    if (bytes.size() != header_bytes + payload_bytes) return false;

    std::vector<ReplayInputFrame> loaded(count);
    if (payload_bytes > 0) {
        std::memcpy(loaded.data(), bytes.data() + header_bytes, payload_bytes);
    }

    const std::uint32_t actual_crc = payload_bytes > 0
        ? crc32_update(0u, reinterpret_cast<const std::uint8_t*>(loaded.data()), payload_bytes)
        : 0u;
    if (actual_crc != expected_crc) return false;

    _replay_frames = std::move(loaded);
    return true;
}

} // namespace droj::core::telemetry
