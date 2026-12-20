// Day 119: Asynchronous task patterns in C++17.
// Compile: g++ -std=c++17 -Wall -Wextra -pthread file.cpp -o day119
//
// C++17 does not have language-level coroutine syntax such as co_await.
// std::async and std::future provide a standard-library way to launch work
// asynchronously and retrieve results. This is an equivalent concept, not
// a direct implementation of Python's asyncio event loop.

#include <chrono>
#include <future>
#include <iostream>
#include <stdexcept>
#include <string>
#include <thread>
#include <vector>

std::string fetchItem(int itemId) {
    std::this_thread::sleep_for(std::chrono::milliseconds(20));
    return "item-" + std::to_string(itemId);
}

int main() {
    try {
        std::cout << "CONCURRENT FUTURES\n";
        std::vector<std::future<std::string>> tasks;
        for (int id = 1; id <= 5; ++id) {
            tasks.push_back(std::async(std::launch::async, fetchItem, id));
        }

        std::vector<std::string> results;
        for (auto& task : tasks) results.push_back(task.get());

        for (const auto& result : results) std::cout << result << '\n';
        if (results.size() != 5 || results.front() != "item-1") {
            throw std::runtime_error("unexpected asynchronous results");
        }

        std::cout << "\nTIMEOUT CONCEPT\n";
        auto slow = std::async(std::launch::async, [] {
            std::this_thread::sleep_for(std::chrono::milliseconds(100));
            return 42;
        });

        if (slow.wait_for(std::chrono::milliseconds(5)) ==
            std::future_status::timeout) {
            std::cout << "Operation exceeded the observation deadline.\n";
        }
        // std::future from std::async may wait in its destructor; wait_for
        // observes a timeout but does not forcibly cancel the running task.
        const int value = slow.get();
        if (value != 42) throw std::runtime_error("unexpected future value");

        std::cout << "All Day 119 async checks passed.\n";
    } catch (const std::exception& error) {
        std::cerr << "Async demonstration failed: " << error.what() << '\n';
        return 1;
    }
    return 0;
}
