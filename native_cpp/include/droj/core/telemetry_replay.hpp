#pragma once

#include <cstdint>
#include <string>
#include <vector>

namespace droj::core::telemetry {

struct FrameBudgetSample {
    std::uint64_t frame_index{0};
    float total_ms{0.0f};
    float ai_ms{0.0f};
    float physics_ms{0.0f};
    float chunk_ms{0.0f};
};

struct PercentileReport {
    float p50_ms{0.0f};
    float p95_ms{0.0f};
    float p99_ms{0.0f};
    float max_ms{0.0f};
    std::size_t sample_count{0};
};

struct ReplayInputFrame {
    std::uint32_t tick{0};
    float move_x{0.0f};
    float move_z{0.0f};
    float aim_x{0.0f};
    float aim_z{0.0f};
    std::uint8_t action_mask{0};
};

/// Кольцевой буфер телеметрии кадров и детерминированный рекордер реплеев с контрольной суммой CRC32.
class TelemetryAndReplayRecorder {
public:
    explicit TelemetryAndReplayRecorder(std::size_t ring_capacity = 512u);

    void push_frame_sample(const FrameBudgetSample& sample);
    [[nodiscard]] PercentileReport compute_percentiles() const;

    void record_input(const ReplayInputFrame& frame);
    [[nodiscard]] std::uint32_t compute_replay_crc32() const noexcept;
    [[nodiscard]] std::vector<std::uint8_t> serialize_replay_binary() const;
    bool deserialize_replay_binary(const std::vector<std::uint8_t>& bytes);

    void clear_replay();
    [[nodiscard]] std::size_t replay_frame_count() const noexcept { return _replay_frames.size(); }

private:
    static std::uint32_t crc32_update(std::uint32_t crc, const std::uint8_t* data, std::size_t len) noexcept;

    std::size_t _ring_capacity{512u};
    std::vector<FrameBudgetSample> _ring;
    std::size_t _ring_write_pos{0};
    std::size_t _ring_filled{0};

    std::vector<ReplayInputFrame> _replay_frames;
};

} // namespace droj::core::telemetry
