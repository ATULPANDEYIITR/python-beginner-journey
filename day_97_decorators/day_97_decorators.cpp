/*
 * decorators.cpp
 *
 * C++17 function decoration using callable wrappers.
 *
 * Demonstrates:
 * - First-class callable objects
 * - Templates and higher-order functions
 * - Function composition
 * - Logging wrappers
 * - Timing wrappers
 * - Validation wrappers
 * - Memoization
 * - Retry policies
 * - Authorization
 * - Stateful decorators
 * - Exception propagation
 * - Testing and edge cases
 *
 * Compile:
 * g++ -std=c++17 -Wall -Wextra -Wpedantic -O2 decorators.cpp -o decorators
 */

#include <algorithm>
#include <chrono>
#include <cmath>
#include <functional>
#include <iostream>
#include <map>
#include <stdexcept>
#include <string>
#include <thread>
#include <tuple>
#include <type_traits>
#include <unordered_map>
#include <utility>
#include <vector>

// ============================================================
// 1. BASIC CALLABLE DECORATOR
// ============================================================

template <typename Function>
auto make_logger(Function function) {
    return [function = std::move(function)](auto&&... args)
        -> decltype(auto) {

        std::cout << "[LOG] Function execution started\n";

        try {
            if constexpr (
                std::is_void_v<
                    std::invoke_result_t<Function&, decltype(args)...>
                >
            ) {
                std::invoke(
                    function,
                    std::forward<decltype(args)>(args)...
                );

                std::cout << "[LOG] Execution completed\n";
            } else {
                decltype(auto) result = std::invoke(
                    function,
                    std::forward<decltype(args)>(args)...
                );

                std::cout << "[LOG] Execution completed\n";
                return result;
            }
        } catch (...) {
            std::cerr << "[ERROR] Function execution failed\n";
            throw;
        }
    };
}


// ============================================================
// 2. EXECUTION TIMER
// ============================================================

template <typename Function>
auto make_timer(Function function) {
    return [function = std::move(function)](auto&&... args)
        -> decltype(auto) {

        const auto start = std::chrono::steady_clock::now();

        try {
            if constexpr (
                std::is_void_v<
                    std::invoke_result_t<Function&, decltype(args)...>
                >
            ) {
                std::invoke(
                    function,
                    std::forward<decltype(args)>(args)...
                );

                const auto elapsed =
                    std::chrono::duration<double>(
                        std::chrono::steady_clock::now() - start
                    ).count();

                std::cout << "[TIME] " << elapsed << " seconds\n";
            } else {
                decltype(auto) result = std::invoke(
                    function,
                    std::forward<decltype(args)>(args)...
                );

                const auto elapsed =
                    std::chrono::duration<double>(
                        std::chrono::steady_clock::now() - start
                    ).count();

                std::cout << "[TIME] " << elapsed << " seconds\n";

                return result;
            }
        } catch (...) {
            throw;
        }
    };
}


// ============================================================
// 3. VALIDATION DECORATOR
// ============================================================

template <typename Function>
auto validate_positive(Function function) {
    return [function = std::move(function)](
        double value,
        auto&&... args
    ) -> decltype(auto) {

        if (!std::isfinite(value) || value <= 0) {
            throw std::invalid_argument(
                "Value must be finite and positive"
            );
        }

        return std::invoke(
            function,
            value,
            std::forward<decltype(args)>(args)...
        );
    };
}


// ============================================================
// 4. STATEFUL CALL COUNTER
// ============================================================

template <typename Function>
class CallCounter {
private:
    Function function_;
    std::size_t count_ = 0;

public:
    explicit CallCounter(Function function)
        : function_(std::move(function)) {}

    template <typename... Args>
    decltype(auto) operator()(Args&&... args) {
        ++count_;

        return std::invoke(
            function_,
            std::forward<Args>(args)...
        );
    }

    std::size_t count() const noexcept {
        return count_;
    }
};

template <typename Function>
auto make_counter(Function function) {
    return CallCounter<Function>(std::move(function));
}


// ============================================================
// 5. PARAMETERIZED RETRY DECORATOR
// ============================================================

template <typename Function>
auto make_retry(Function function, int attempts) {
    if (attempts < 1 || attempts > 10) {
        throw std::invalid_argument("Invalid retry count");
    }

    return [function = std::move(function), attempts](
        auto&&... args
    ) -> decltype(auto) {

        for (int attempt = 0; attempt < attempts; ++attempt) {
            try {
                return std::invoke(
                    function,
                    std::forward<decltype(args)>(args)...
                );
            } catch (const std::runtime_error&) {
                if (attempt == attempts - 1) {
                    throw;
                }

                const int wait_ms = 10 * (1 << attempt);

                std::this_thread::sleep_for(
                    std::chrono::milliseconds(wait_ms)
                );
            }
        }

        throw std::runtime_error("Retry limit exhausted");
    };
}


// ============================================================
// 6. MEMOIZATION DECORATOR
// ============================================================

class FibonacciCache {
private:
    std::unordered_map<int, long long> cache_;

    long long calculate(int number) {
        if (number < 0 || number > 90) {
            throw std::out_of_range(
                "Input must be between 0 and 90"
            );
        }

        if (number < 2) {
            return number;
        }

        auto found = cache_.find(number);

        if (found != cache_.end()) {
            return found->second;
        }

        const long long result =
            calculate(number - 1) + calculate(number - 2);

        cache_[number] = result;

        return result;
    }

public:
    long long operator()(int number) {
        return calculate(number);
    }

    std::size_t cache_size() const {
        return cache_.size();
    }
};


// ============================================================
// 7. AUTHORIZATION DECORATOR
// ============================================================

enum class Role {
    Developer,
    Reviewer,
    Administrator
};

struct User {
    std::string username;
    std::vector<Role> roles;
};

template <typename Function>
auto require_role(Function function, Role required_role) {
    return [
        function = std::move(function),
        required_role
    ](const User& user, auto&&... args) -> decltype(auto) {

        const bool authorized = std::find(
            user.roles.begin(),
            user.roles.end(),
            required_role
        ) != user.roles.end();

        if (!authorized) {
            throw std::runtime_error("Permission denied");
        }

        return std::invoke(
            function,
            std::forward<decltype(args)>(args)...
        );
    };
}


// ============================================================
// 8. FUNCTION COMPOSITION
// ============================================================

template <typename First, typename Second>
auto compose(First first, Second second) {
    return [
        first = std::move(first),
        second = std::move(second)
    ](auto&&... args) -> decltype(auto) {

        return first(
            second(std::forward<decltype(args)>(args)...)
        );
    };
}


// ============================================================
// 9. REPOSITORY GOVERNANCE SCENARIO
// ============================================================

struct Repository {
    int id;
    std::string name;
    bool active;
};

class RepositoryService {
public:
    Repository get_repository(int id) const {
        if (id <= 0) {
            throw std::invalid_argument(
                "Repository ID must be positive"
            );
        }

        return {
            id,
            "governance-engine",
            true
        };
    }
};


// ============================================================
// 10. TESTING
// ============================================================

void run_tests() {
    auto logged_add = make_logger(
        [](int a, int b) {
            return a + b;
        }
    );

    if (logged_add(10, 20) != 30) {
        throw std::runtime_error("Logger test failed");
    }

    auto timed_square = make_timer(
        [](int value) {
            return value * value;
        }
    );

    if (timed_square(5) != 25) {
        throw std::runtime_error("Timer test failed");
    }

    auto positive_square = validate_positive(
        [](double value) {
            return value * value;
        }
    );

    if (positive_square(4.0) != 16.0) {
        throw std::runtime_error("Validation test failed");
    }

    bool rejected = false;

    try {
        positive_square(-1.0);
    } catch (const std::invalid_argument&) {
        rejected = true;
    }

    if (!rejected) {
        throw std::runtime_error(
            "Negative input was not rejected"
        );
    }

    auto counted = make_counter(
        [](int value) {
            return value * 2;
        }
    );

    counted(5);
    counted(10);

    if (counted.count() != 2) {
        throw std::runtime_error("Counter test failed");
    }

    FibonacciCache fibonacci;

    if (fibonacci(10) != 55) {
        throw std::runtime_error("Fibonacci test failed");
    }

    if (fibonacci(20) != 6765) {
        throw std::runtime_error("Cache test failed");
    }

    User administrator{
        "admin",
        {Role::Administrator}
    };

    auto delete_repository = require_role(
        [](int id) {
            return "Deleted repository " + std::to_string(id);
        },
        Role::Administrator
    );

    if (delete_repository(administrator, 100) !=
        "Deleted repository 100") {
        throw std::runtime_error("Authorization test failed");
    }

    User developer{
        "developer",
        {Role::Developer}
    };

    rejected = false;

    try {
        delete_repository(developer, 100);
    } catch (const std::runtime_error&) {
        rejected = true;
    }

    if (!rejected) {
        throw std::runtime_error(
            "Unauthorized request was accepted"
        );
    }

    auto add_one = [](int value) {
        return value + 1;
    };

    auto double_value = [](int value) {
        return value * 2;
    };

    auto composed = compose(add_one, double_value);

    if (composed(5) != 11) {
        throw std::runtime_error("Composition test failed");
    }

    std::cout << "All C++ tests passed.\n";
}


// ============================================================
// 11. MAIN
// ============================================================

int main() {
    try {
        std::cout << "\n1. FUNCTION DECORATION\n";

        auto operation = make_logger(
            [](int a, int b) {
                return a * b;
            }
        );

        std::cout << "Result: " << operation(8, 5) << "\n";

        std::cout << "\n2. EXECUTION TIMING\n";

        auto calculation = make_timer(
            [](int limit) {
                long long total = 0;

                for (int i = 0; i < limit; ++i) {
                    total += i;
                }

                return total;
            }
        );

        std::cout << "Sum: " << calculation(100000) << "\n";

        std::cout << "\n3. STATEFUL DECORATOR\n";

        auto tracked = make_counter(
            [](int value) {
                return value * 3;
            }
        );

        std::cout << tracked(10) << "\n";
        std::cout << tracked(20) << "\n";
        std::cout << "Calls: " << tracked.count() << "\n";

        std::cout << "\n4. MEMOIZATION\n";

        FibonacciCache fibonacci;

        std::cout << "Fibonacci(40): "
                  << fibonacci(40) << "\n";

        std::cout << "Cached values: "
                  << fibonacci.cache_size() << "\n";

        std::cout << "\n5. RETRY POLICY\n";

        int attempts = 0;

        auto unstable_operation = make_retry(
            [&attempts]() {
                ++attempts;

                if (attempts < 3) {
                    throw std::runtime_error(
                        "Temporary failure"
                    );
                }

                return std::string("Operation succeeded");
            },
            3
        );

        std::cout << unstable_operation() << "\n";

        std::cout << "\n6. AUTHORIZATION\n";

        User admin{
            "system_admin",
            {Role::Administrator, Role::Reviewer}
        };

        auto remove_repository = require_role(
            [](int id) {
                return "Repository " +
                    std::to_string(id) + " removed";
            },
            Role::Administrator
        );

        std::cout << remove_repository(admin, 101) << "\n";

        std::cout << "\n7. REPOSITORY SERVICE\n";

        RepositoryService service;

        Repository repository = service.get_repository(101);

        std::cout << repository.name
                  << " | Active: "
                  << std::boolalpha
                  << repository.active
                  << "\n";

        std::cout << "\n8. TESTING\n";

        run_tests();

    } catch (const std::exception& error) {
        std::cerr << "Application failure: "
                  << error.what() << "\n";

        return 1;
    }

    return 0;
}
