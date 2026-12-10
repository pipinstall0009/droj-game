#pragma once

#include <atomic>
#include <condition_variable>
#include <cstddef>
#include <cstdint>
#include <deque>
#include <functional>
#include <memory>
#include <mutex>
#include <thread>
#include <vector>

namespace droj::core::jobs {

/// Атомарный счётчик зависимостей для барьерной синхронизации пачек задач.
class JobCounter {
public:
    explicit JobCounter(std::int32_t initial = 0) noexcept : _count(initial) {}

    void add(std::int32_t delta = 1) noexcept {
        _count.fetch_add(delta, std::memory_order_acq_rel);
    }

    void decrement() noexcept {
        if (_count.fetch_sub(1, std::memory_order_acq_rel) == 1) {
            std::lock_guard<std::mutex> lock(_wait_mutex);
            _cv.notify_all();
        }
    }

    [[nodiscard]] std::int32_t value() const noexcept {
        return _count.load(std::memory_order_acquire);
    }

    void wait_until_zero() noexcept {
        std::unique_lock<std::mutex> lock(_wait_mutex);
        _cv.wait(lock, [this]() { return _count.load(std::memory_order_acquire) <= 0; });
    }

private:
    std::atomic<std::int32_t> _count{0};
    std::mutex _wait_mutex;
    std::condition_variable _cv;
};

struct JobTask {
    std::function<void()> fn;
    JobCounter* counter{nullptr};
};

/// Двусторонняя очередь с кражей задач (Work-Stealing Deque):
/// владелец берёт с хвоста (LIFO для лучшей локальности кэша), воры крадут с головы (FIFO).
class WorkStealingDeque {
public:
    void push_bottom(JobTask task);
    bool pop_bottom(JobTask& out_task);
    bool steal_top(JobTask& out_task);
    [[nodiscard]] bool empty() const;

private:
    mutable std::mutex _mutex;
    std::deque<JobTask> _deque;
};

/// Многопоточная система задач (Job System) с балансировкой нагрузки через Work-Stealing и parallel_for.
class JobSystem {
public:
    explicit JobSystem(std::size_t worker_count = 0);
    ~JobSystem();

    JobSystem(const JobSystem&) = delete;
    JobSystem& operator=(const JobSystem&) = delete;

    void submit(std::function<void()> task, JobCounter* counter = nullptr);
    void wait_for_counter(JobCounter& counter);

    template <typename Func>
    void parallel_for(std::size_t begin, std::size_t end, std::size_t grain_size, Func&& fn) {
        if (end <= begin) return;
        const std::size_t total = end - begin;
        const std::size_t grain = grain_size > 0 ? grain_size : 1u;

        if (_workers.empty() || total <= grain) {
            for (std::size_t i = begin; i < end; ++i) {
                fn(i);
            }
            return;
        }

        const std::size_t chunk_count = (total + grain - 1u) / grain;
        JobCounter counter(static_cast<std::int32_t>(chunk_count));

        for (std::size_t c = 0; c < chunk_count; ++c) {
            const std::size_t c_begin = begin + c * grain;
            const std::size_t c_end = std::min(end, c_begin + grain);
            submit([c_begin, c_end, &fn]() {
                for (std::size_t idx = c_begin; idx < c_end; ++idx) {
                    fn(idx);
                }
            }, &counter);
        }

        wait_for_counter(counter);
    }

    [[nodiscard]] std::size_t worker_count() const noexcept { return _workers.size(); }
    [[nodiscard]] std::uint64_t completed_jobs() const noexcept {
        return _completed_jobs.load(std::memory_order_relaxed);
    }

private:
    void worker_loop(std::size_t worker_index);
    bool try_pop_or_steal(std::size_t self_index, JobTask& out_task);
    void execute_task(JobTask& task);

    std::vector<std::unique_ptr<WorkStealingDeque>> _queues;
    std::vector<std::thread> _workers;
    std::atomic<bool> _running{false};
    std::atomic<std::size_t> _round_robin{0};
    std::atomic<std::uint64_t> _completed_jobs{0};

    std::mutex _wake_mutex;
    std::condition_variable _wake_cv;
};

} // namespace droj::core::jobs
