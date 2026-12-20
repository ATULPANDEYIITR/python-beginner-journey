// Day 118: Threads, futures, and concurrent programming in C++17.
// Compile: g++ -std=c++17 -Wall -Wextra -pthread file.cpp -o day118
//
// std::thread starts an independent thread. std::async can run a callable
// asynchronously and return its result through std::future. Shared output is
// protected by a mutex; the completion counter uses std::atomic.

#include <atomic>
#include <future>
#include <iostream>
#include <mutex>
#include <stdexcept>
#include <thread>
#include <vector>

long long sumSquares(int limit) {
    long long total = 0;
    for (int value = 1; value <= limit; ++value) {
        total += static_cast<long long>(value) * value;
    }
    return total;
}

int main() {
    try {
        std::mutex outputMutex;
        std::atomic<int> completed{0};
        std::vector<std::thread> threads;

        for (int task = 1; task <= 3; ++task) {
            threads.emplace_back([task, &outputMutex, &completed] {
                {
                    std::lock_guard<std::mutex> guard(outputMutex);
                    std::cout << "Thread task " << task
                              << " running on thread " << std::this_thread::get_id()
                              << '\n';
                }
                ++completed;
            });
        }

        for (auto& worker : threads) worker.join();
        if (completed.load() != 3) {
            throw std::runtime_error("not all thread tasks completed");
        }

        std::cout << "\nASYNC CPU TASKS\n";
        std::vector<std::future<long long>> futures;
        for (int limit : {10000, 12000, 14000}) {
            futures.push_back(std::async(
                std::launch::async, sumSquares, limit
            ));
        }

        for (std::size_t index = 0; index < futures.size(); ++index) {
            const long long result = futures[index].get();
            const int limit = std::vector<int>{10000, 12000, 14000}[index];
            if (result != sumSquares(limit)) {
                throw std::runtime_error("incorrect future result");
            }
            std::cout << limit << " -> " << result << '\n';
        }

        std::cout << "All Day 118 concurrency checks passed.\n";
    } catch (const std::exception& error) {
        std::cerr << "Concurrency failure: " << error.what() << '\n';
        return 1;
    }
    return 0;
}
