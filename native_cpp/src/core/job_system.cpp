#include "droj/core/job_system.hpp"

#include <algorithm>

namespace droj::core::jobs {

void WorkStealingDeque::push_bottom(JobTask task) {
    std::lock_guard<std::mutex> lock(_mutex);
    _deque.push_back(std::move(task));
}

bool WorkStealingDeque::pop_bottom(JobTask& out_task) {
    std::lock_guard<std::mutex> lock(_mutex);
    if (_deque.empty()) return false;
    out_task = std::move(_deque.back());
    _deque.pop_back();
    return true;
}

bool WorkStealingDeque::steal_top(JobTask& out_task) {
    std::lock_guard<std::mutex> lock(_mutex);
    if (_deque.empty()) return false;
    out_task = std::move(_deque.front());
    _deque.pop_front();
    return true;
}

bool WorkStealingDeque::empty() const {
    std::lock_guard<std::mutex> lock(_mutex);
    return _deque.empty();
}

JobSystem::JobSystem(std::size_t worker_count) {
    std::size_t count = worker_count;
    if (count == 0) {
        const unsigned hw = std::thread::hardware_concurrency();
        count = hw > 1 ? static_cast<std::size_t>(hw - 1u) : 2u;
    }

    _running.store(true, std::memory_order_release);
    _queues.reserve(count);
    for (std::size_t i = 0; i < count; ++i) {
        _queues.push_back(std::make_unique<WorkStealingDeque>());
    }

    _workers.reserve(count);
    for (std::size_t i = 0; i < count; ++i) {
        _workers.emplace_back([this, i]() { worker_loop(i); });
    }
}

JobSystem::~JobSystem() {
    _running.store(false, std::memory_order_release);
    {
        std::lock_guard<std::mutex> lock(_wake_mutex);
        _wake_cv.notify_all();
    }
    for (auto& t : _workers) {
        if (t.joinable()) {
            t.join();
        }
    }
}

void JobSystem::submit(std::function<void()> task, JobCounter* counter) {
    if (!task) {
        if (counter) counter->decrement();
        return;
    }

    if (_queues.empty()) {
        JobTask jt{std::move(task), counter};
        execute_task(jt);
        return;
    }

    const std::size_t target_idx = _round_robin.fetch_add(1u, std::memory_order_relaxed) % _queues.size();
    _queues[target_idx]->push_bottom(JobTask{std::move(task), counter});

    std::lock_guard<std::mutex> lock(_wake_mutex);
    _wake_cv.notify_one();
}

void JobSystem::wait_for_counter(JobCounter& counter) {
    while (counter.value() > 0) {
        JobTask task;
        if (try_pop_or_steal(0, task)) {
            execute_task(task);
        } else {
            std::this_thread::yield();
        }
    }
}

void JobSystem::worker_loop(std::size_t worker_index) {
    while (_running.load(std::memory_order_acquire)) {
        JobTask task;
        if (try_pop_or_steal(worker_index, task)) {
            execute_task(task);
            continue;
        }

        std::unique_lock<std::mutex> lock(_wake_mutex);
        _wake_cv.wait_for(lock, std::chrono::microseconds(250), [this]() {
            if (!_running.load(std::memory_order_acquire)) return true;
            for (const auto& q : _queues) {
                if (!q->empty()) return true;
            }
            return false;
        });
    }
}

bool JobSystem::try_pop_or_steal(std::size_t self_index, JobTask& out_task) {
    if (_queues.empty()) return false;

    if (self_index < _queues.size() && _queues[self_index]->pop_bottom(out_task)) {
        return true;
    }

    const std::size_t n = _queues.size();
    for (std::size_t offset = 1; offset < n; ++offset) {
        const std::size_t victim = (self_index + offset) % n;
        if (_queues[victim]->steal_top(out_task)) {
            return true;
        }
    }
    return false;
}

void JobSystem::execute_task(JobTask& task) {
    if (task.fn) {
        task.fn();
        _completed_jobs.fetch_add(1u, std::memory_order_relaxed);
    }
    if (task.counter) {
        task.counter->decrement();
    }
}

} // namespace droj::core::jobs
