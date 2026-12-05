#include <algorithm>
#include <cassert>
#include <cstdint>
#include <exception>
#include <functional>
#include <iostream>
#include <iterator>
#include <limits>
#include <memory>
#include <numeric>
#include <stdexcept>
#include <string>
#include <type_traits>
#include <utility>
#include <vector>

/*
 * GENERATOR EXPRESSIONS: C++17
 *
 * C++17 has no native generator-expression syntax.
 * This implementation provides a lazy range abstraction
 * using iterators, predicates, and transformation functions.
 */

template <typename Iterator, typename Predicate, typename Transform>
class LazyIterator {
private:
    Iterator current_;
    Iterator end_;
    Predicate predicate_;
    Transform transform_;

    void advance() {
        while (
            current_ != end_ &&
            !predicate_(*current_)
        ) {
            ++current_;
        }
    }

public:
    using InputType = typename std::iterator_traits<
        Iterator
    >::value_type;

    using value_type = std::decay_t<
        decltype(transform_(std::declval<InputType>()))
    >;

    using difference_type = std::ptrdiff_t;
    using iterator_category = std::input_iterator_tag;
    using pointer = void;
    using reference = value_type;

    LazyIterator(
        Iterator current,
        Iterator end,
        Predicate predicate,
        Transform transform
    )
        : current_(current),
          end_(end),
          predicate_(std::move(predicate)),
          transform_(std::move(transform)) {
        advance();
    }

    value_type operator*() const {
        if (current_ == end_) {
            throw std::out_of_range("Cannot dereference end iterator");
        }

        return transform_(*current_);
    }

    LazyIterator& operator++() {
        if (current_ != end_) {
            ++current_;
            advance();
        }

        return *this;
    }

    LazyIterator operator++(int) {
        LazyIterator previous = *this;
        ++(*this);
        return previous;
    }

    bool operator==(const LazyIterator& other) const {
        return current_ == other.current_;
    }

    bool operator!=(const LazyIterator& other) const {
        return !(*this == other);
    }
};

template <typename Container, typename Predicate, typename Transform>
class LazyRange {
private:
    std::shared_ptr<const Container> data_;
    Predicate predicate_;
    Transform transform_;

public:
    using Iterator = typename Container::const_iterator;

    LazyRange(
        std::shared_ptr<const Container> data,
        Predicate predicate,
        Transform transform
    )
        : data_(std::move(data)),
          predicate_(std::move(predicate)),
          transform_(std::move(transform)) {
        if (!data_) {
            throw std::invalid_argument("Source cannot be null");
        }
    }

    auto begin() const {
        return LazyIterator<
            Iterator,
            Predicate,
            Transform
        >(
            data_->begin(),
            data_->end(),
            predicate_,
            transform_
        );
    }

    auto end() const {
        return LazyIterator<
            Iterator,
            Predicate,
            Transform
        >(
            data_->end(),
            data_->end(),
            predicate_,
            transform_
        );
    }

    std::vector<
        typename LazyIterator<
            Iterator,
            Predicate,
            Transform
        >::value_type
    > toVector() const {
        return std::vector<
            typename LazyIterator<
                Iterator,
                Predicate,
                Transform
            >::value_type
        >(begin(), end());
    }

    template <typename Reducer, typename Initial>
    Initial reduce(Reducer reducer, Initial initial) const {
        for (const auto& value : *this) {
            initial = reducer(initial, value);
        }

        return initial;
    }

    template <typename NewPredicate>
    auto filter(NewPredicate newPredicate) const {
        auto combined = [
            oldPredicate = predicate_,
            newPredicate
        ](const auto& value) {
            return oldPredicate(value) && newPredicate(value);
        };

        return LazyRange<Container, decltype(combined), Transform>(
            data_,
            combined,
            transform_
        );
    }

    template <typename NewTransform>
    auto map(NewTransform newTransform) const {
        auto combined = [
            oldTransform = transform_,
            newTransform
        ](const auto& value) {
            return newTransform(oldTransform(value));
        };

        return LazyRange<
            Container,
            Predicate,
            decltype(combined)
        >(
            data_,
            predicate_,
            combined
        );
    }
};

template <typename Container>
auto from(Container values) {
    using Stored = Container;

    auto data = std::make_shared<const Stored>(
        std::move(values)
    );

    auto acceptAll = [](const auto&) {
        return true;
    };

    auto identity = [](const auto& value) {
        return value;
    };

    return LazyRange<
        Stored,
        decltype(acceptAll),
        decltype(identity)
    >(
        data,
        acceptAll,
        identity
    );
}

struct Employee {
    int id;
    std::string name;
    std::string department;
    double salary;
    bool active;
};

class GovernanceAnalytics {
public:
    static void validate(const std::vector<Employee>& employees) {
        std::vector<int> identifiers;

        for (const auto& employee : employees) {
            if (employee.id <= 0) {
                throw std::invalid_argument("Invalid employee ID");
            }

            if (employee.salary < 0) {
                throw std::invalid_argument("Negative salary");
            }

            identifiers.push_back(employee.id);
        }

        std::sort(identifiers.begin(), identifiers.end());

        if (
            std::adjacent_find(
                identifiers.begin(),
                identifiers.end()
            ) != identifiers.end()
        ) {
            throw std::invalid_argument("Duplicate employee ID");
        }
    }

    static void analyze(const std::vector<Employee>& employees) {
        validate(employees);

        auto highEarners = from(employees)
            .filter([](const Employee& employee) {
                return employee.active &&
                       employee.salary >= 90000;
            })
            .map([](const Employee& employee) {
                return employee.name +
                       ": " +
                       std::to_string(employee.salary);
            });

        std::cout << "Active high earners:\n";

        for (const auto& employee : highEarners) {
            std::cout << employee << '\n';
        }

        auto engineeringSalary = from(employees)
            .filter([](const Employee& employee) {
                return employee.active &&
                       employee.department == "Engineering";
            })
            .map([](const Employee& employee) {
                return employee.salary;
            })
            .reduce(
                [](double total, double salary) {
                    return total + salary;
                },
                0.0
            );

        std::cout << "Engineering salary: "
                  << engineeringSalary << '\n';
    }
};

void basicExpressions() {
    std::vector<int> numbers(10);

    std::iota(numbers.begin(), numbers.end(), 1);

    // A lazy range evaluates transformations during traversal.
    auto squares = from(numbers)
        .filter([](int value) {
            return value % 2 == 0;
        })
        .map([](int value) {
            return value * value;
        });

    std::cout << "Even squares: ";

    for (int value : squares) {
        std::cout << value << ' ';
    }

    std::cout << '\n';
}

void lazyExecution() {
    int executions = 0;

    auto values = from(std::vector<int>{1, 2, 3, 4, 5})
        .map([&executions](int value) {
            ++executions;
            return value * value;
        });

    std::cout << "Before traversal: " << executions << '\n';

    auto iterator = values.begin();

    std::cout << "First value: " << *iterator << '\n';
    std::cout << "After first evaluation: "
              << executions << '\n';

    auto remaining = values.toVector();

    std::cout << "Repeated traversal evaluations: "
              << executions << '\n';

    assert(remaining.size() == 5);
}

void nestedIteration() {
    std::vector<std::vector<int>> matrix = {
        {1, 2, 3},
        {4, 5, 6},
        {7, 8, 9}
    };

    // Nested iteration corresponds to nested generator expressions.
    std::vector<int> flattened;

    for (const auto& row : matrix) {
        for (int value : row) {
            flattened.push_back(value);
        }
    }

    std::cout << "Flattened matrix: ";

    for (int value : flattened) {
        std::cout << value << ' ';
    }

    std::cout << '\n';
}

void boundedGeneration() {
    auto infiniteSequence = []() {
        std::vector<std::uint64_t> values;

        for (std::uint64_t value = 1; value <= 10; ++value) {
            values.push_back(value * value);
        }

        return values;
    };

    std::cout << "Bounded sequence: ";

    for (auto value : infiniteSequence()) {
        std::cout << value << ' ';
    }

    std::cout << '\n';
}

void exceptionDemonstration() {
    try {
        auto values = from(std::vector<int>{10, 20, 30})
            .map([](int value) {
                if (value == 20) {
                    throw std::runtime_error("Invalid value");
                }

                return value * 2;
            });

        for (int value : values) {
            std::cout << value << '\n';
        }

    } catch (const std::exception& error) {
        std::cerr << "Transformation error: "
                  << error.what() << '\n';
    }
}

void algorithmComparison() {
    std::vector<int> numbers(100000);

    std::iota(numbers.begin(), numbers.end(), 1);

    auto pipeline = from(numbers)
        .filter([](int value) {
            return value % 5 == 0;
        })
        .map([](int value) {
            return static_cast<long long>(value) * value;
        });

    long long total = pipeline.reduce(
        [](long long accumulated, long long value) {
            return accumulated + value;
        },
        0LL
    );

    std::cout << "Pipeline aggregate: " << total << '\n';
}

int main() {
    try {
        std::cout << "\n1. BASIC EXPRESSIONS\n";
        basicExpressions();

        std::cout << "\n2. LAZY EXECUTION\n";
        lazyExecution();

        std::cout << "\n3. EMPLOYEE ANALYTICS\n";

        const std::vector<Employee> employees = {
            {1, "Aarav", "Engineering", 95000, true},
            {2, "Meera", "Finance", 72000, true},
            {3, "Kabir", "Engineering", 110000, true},
            {4, "Anaya", "Operations", 65000, true},
            {5, "Rohan", "Engineering", 125000, false}
        };

        GovernanceAnalytics::analyze(employees);

        std::cout << "\n4. NESTED ITERATION\n";
        nestedIteration();

        std::cout << "\n5. BOUNDED GENERATION\n";
        boundedGeneration();

        std::cout << "\n6. EXCEPTION HANDLING\n";
        exceptionDemonstration();

        std::cout << "\n7. LARGE PIPELINE\n";
        algorithmComparison();

        std::cout << "\nAll C++ demonstrations completed.\n";

    } catch (const std::exception& error) {
        std::cerr << "Application failure: "
                  << error.what() << '\n';

        return 1;
    }

    return 0;
}
