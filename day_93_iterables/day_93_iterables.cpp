#include <algorithm>
#include <cassert>
#include <chrono>
#include <cmath>
#include <cstddef>
#include <functional>
#include <iomanip>
#include <iostream>
#include <iterator>
#include <limits>
#include <map>
#include <memory>
#include <numeric>
#include <optional>
#include <set>
#include <stdexcept>
#include <string>
#include <type_traits>
#include <utility>
#include <vector>

// ---------------------------------------------------------
// 1. ITERABLE FUNDAMENTALS
// ---------------------------------------------------------

void demonstrateFundamentals() {
    std::vector<int> numbers{10, 20, 30, 40};
    std::string text = "CPP17";
    std::set<int> unique{1, 2, 3};
    std::map<std::string, int> mapping{
        {"Python", 3},
        {"C++", 17}
    };

    std::cout << "\n--- Iterable Fundamentals ---\n";

    for (int number : numbers) {
        std::cout << number << " ";
    }

    std::cout << "\nCharacters: ";

    for (char character : text) {
        std::cout << character << " ";
    }

    std::cout << "\nSet size: " << unique.size() << "\n";
    std::cout << "Map size: " << mapping.size() << "\n";
}

// ---------------------------------------------------------
// 2. CUSTOM ITERABLE USING ITERATOR CLASS
// ---------------------------------------------------------

class NumericRange {
public:
    class Iterator {
    private:
        long long current_;
        long long step_;

    public:
        using iterator_category = std::input_iterator_tag;
        using value_type = long long;
        using difference_type = std::ptrdiff_t;
        using pointer = const long long*;
        using reference = const long long&;

        Iterator(long long current, long long step)
            : current_(current), step_(step) {}

        long long operator*() const {
            return current_;
        }

        Iterator& operator++() {
            current_ += step_;
            return *this;
        }

        Iterator operator++(int) {
            Iterator copy = *this;
            ++(*this);
            return copy;
        }

        bool operator==(const Iterator& other) const {
            return current_ == other.current_;
        }

        bool operator!=(const Iterator& other) const {
            return !(*this == other);
        }
    };

private:
    long long start_;
    long long stop_;
    long long step_;

public:
    NumericRange(long long start, long long stop, long long step = 1)
        : start_(start), stop_(stop), step_(step) {

        if (step == 0) {
            throw std::invalid_argument("Step cannot be zero.");
        }

        if (step > 0 && start > stop) {
            throw std::invalid_argument("Invalid positive range.");
        }

        if (step < 0 && start < stop) {
            throw std::invalid_argument("Invalid negative range.");
        }
    }

    Iterator begin() const {
        return Iterator(start_, step_);
    }

    Iterator end() const {
        return Iterator(stop_, step_);
    }
};

// ---------------------------------------------------------
// 3. CUSTOM INPUT ITERATOR
// ---------------------------------------------------------

class Countdown {
private:
    int start_;

public:
    explicit Countdown(int start) : start_(start) {
        if (start < 0) {
            throw std::invalid_argument("Countdown cannot be negative.");
        }
    }

    class Iterator {
    private:
        int current_;

    public:
        using iterator_category = std::input_iterator_tag;
        using value_type = int;
        using difference_type = std::ptrdiff_t;
        using pointer = const int*;
        using reference = const int&;

        explicit Iterator(int current) : current_(current) {}

        int operator*() const {
            return current_;
        }

        Iterator& operator++() {
            --current_;
            return *this;
        }

        bool operator==(const Iterator& other) const {
            return current_ == other.current_;
        }

        bool operator!=(const Iterator& other) const {
            return !(*this == other);
        }
    };

    Iterator begin() const {
        return Iterator(start_);
    }

    Iterator end() const {
        return Iterator(-1);
    }
};

// ---------------------------------------------------------
// 4. GENERATOR-LIKE LAZY ITERATION
// ---------------------------------------------------------

class FibonacciIterator {
private:
    long long previous_ = 0;
    long long current_ = 1;
    std::size_t remaining_;

public:
    explicit FibonacciIterator(std::size_t count)
        : remaining_(count) {}

    std::optional<long long> next() {
        if (remaining_ == 0) {
            return std::nullopt;
        }

        long long result = previous_;

        if (current_ > std::numeric_limits<long long>::max() - previous_) {
            throw std::overflow_error("Fibonacci overflow.");
        }

        previous_ = current_;
        current_ += result;
        --remaining_;

        return result;
    }
};

// ---------------------------------------------------------
// 5. ITERATOR-BASED TRANSFORMATIONS
// ---------------------------------------------------------

template <typename Iterator, typename Function>
auto transformToVector(
    Iterator first,
    Iterator last,
    Function function
) {
    using Result = decltype(function(*first));

    std::vector<Result> output;

    std::transform(
        first,
        last,
        std::back_inserter(output),
        function
    );

    return output;
}

template <typename Iterator, typename Predicate>
auto filterToVector(
    Iterator first,
    Iterator last,
    Predicate predicate
) {
    using Value = typename std::iterator_traits<Iterator>::value_type;

    std::vector<Value> output;

    std::copy_if(
        first,
        last,
        std::back_inserter(output),
        predicate
    );

    return output;
}

// ---------------------------------------------------------
// 6. REUSABLE PIPELINE
// ---------------------------------------------------------

template <typename T>
class Pipeline {
private:
    std::vector<T> data_;

public:
    explicit Pipeline(std::vector<T> values)
        : data_(std::move(values)) {}

    template <typename Predicate>
    Pipeline<T> filter(Predicate predicate) const {
        std::vector<T> result;

        std::copy_if(
            data_.begin(),
            data_.end(),
            std::back_inserter(result),
            predicate
        );

        return Pipeline<T>(std::move(result));
    }

    template <typename Function>
    auto map(Function function) const {
        using U = decltype(function(std::declval<T>()));

        std::vector<U> result;
        result.reserve(data_.size());

        std::transform(
            data_.begin(),
            data_.end(),
            std::back_inserter(result),
            function
        );

        return Pipeline<U>(std::move(result));
    }

    Pipeline<T> take(std::size_t count) const {
        count = std::min(count, data_.size());

        return Pipeline<T>(
            std::vector<T>(
                data_.begin(),
                data_.begin() + static_cast<std::ptrdiff_t>(count)
            )
        );
    }

    const std::vector<T>& collect() const {
        return data_;
    }

    std::size_t size() const {
        return data_.size();
    }
};

// ---------------------------------------------------------
// 7. REPOSITORY DATA PROCESSING
// ---------------------------------------------------------

enum class RecordStatus {
    Valid,
    Invalid,
    Processed
};

struct DataRecord {
    int id;
    double value;
    RecordStatus status;
};

class RecordProcessor {
private:
    std::vector<DataRecord> records_;

public:
    void addRecord(DataRecord record) {
        if (record.id <= 0) {
            throw std::invalid_argument("Record ID must be positive.");
        }

        if (!std::isfinite(record.value)) {
            throw std::invalid_argument("Record value must be finite.");
        }

        auto duplicate = std::find_if(
            records_.begin(),
            records_.end(),
            [&](const DataRecord& existing) {
                return existing.id == record.id;
            }
        );

        if (duplicate != records_.end()) {
            throw std::invalid_argument("Duplicate record ID.");
        }

        records_.push_back(record);
    }

    double total() const {
        return std::accumulate(
            records_.begin(),
            records_.end(),
            0.0,
            [](double sum, const DataRecord& record) {
                return sum + record.value;
            }
        );
    }

    double average() const {
        if (records_.empty()) {
            return 0.0;
        }

        return total() / static_cast<double>(records_.size());
    }

    std::vector<DataRecord> above(double threshold) const {
        return filterToVector(
            records_.begin(),
            records_.end(),
            [&](const DataRecord& record) {
                return record.value > threshold;
            }
        );
    }

    const std::vector<DataRecord>& records() const {
        return records_;
    }
};

// ---------------------------------------------------------
// 8. GENERIC ITERABLE VALIDATION
// ---------------------------------------------------------

template <typename Container>
double calculateTotal(const Container& values) {
    double total = 0.0;

    for (const auto& value : values) {
        if constexpr (std::is_arithmetic_v<
            std::decay_t<decltype(value)>
        >) {
            double numeric = static_cast<double>(value);

            if (!std::isfinite(numeric)) {
                throw std::invalid_argument("Non-finite value.");
            }

            total += numeric;
        } else {
            throw std::invalid_argument("Non-numeric element.");
        }
    }

    return total;
}

// ---------------------------------------------------------
// 9. STREAM-LIKE ITERATION
// ---------------------------------------------------------

template <typename Iterator>
void displayRange(Iterator first, Iterator last) {
    for (; first != last; ++first) {
        std::cout << *first << " ";
    }

    std::cout << "\n";
}

// ---------------------------------------------------------
// 10. PERFORMANCE BENCHMARK
// ---------------------------------------------------------

void benchmark(std::size_t size = 100000) {
    if (size == 0) {
        throw std::invalid_argument("Benchmark size must be positive.");
    }

    using Clock = std::chrono::steady_clock;

    auto start = Clock::now();

    std::vector<long long> values(size);

    std::iota(values.begin(), values.end(), 1);

    long long total = std::accumulate(
        values.begin(),
        values.end(),
        0LL
    );

    auto end = Clock::now();

    auto duration =
        std::chrono::duration<double, std::milli>(end - start);

    std::cout << "\n--- Benchmark ---\n";
    std::cout << "Elements: " << size << "\n";
    std::cout << "Total: " << total << "\n";
    std::cout << "Duration: " << duration.count() << " ms\n";
}

// ---------------------------------------------------------
// 11. TESTS
// ---------------------------------------------------------

void runTests() {
    NumericRange range(1, 6);

    std::vector<long long> values;

    for (auto value : range) {
        values.push_back(value);
    }

    assert((values == std::vector<long long>{1, 2, 3, 4, 5}));

    Countdown countdown(3);

    std::vector<int> countdownValues;

    for (int value : countdown) {
        countdownValues.push_back(value);
    }

    assert((countdownValues == std::vector<int>{3, 2, 1, 0}));

    FibonacciIterator fibonacci(7);

    std::vector<long long> sequence;

    while (auto value = fibonacci.next()) {
        sequence.push_back(*value);
    }

    assert((sequence == std::vector<long long>{
        0, 1, 1, 2, 3, 5, 8
    }));

    auto transformed = transformToVector(
        values.begin(),
        values.end(),
        [](long long value) {
            return value * value;
        }
    );

    assert((transformed == std::vector<long long>{
        1, 4, 9, 16, 25
    }));

    auto filtered = filterToVector(
        values.begin(),
        values.end(),
        [](long long value) {
            return value % 2 == 0;
        }
    );

    assert((filtered == std::vector<long long>{2, 4}));

    auto pipeline = Pipeline<int>({1, 2, 3, 4, 5, 6})
        .filter([](int value) {
            return value % 2 == 0;
        })
        .map([](int value) {
            return value * value;
        })
        .take(2);

    assert((pipeline.collect() == std::vector<int>{4, 16}));

    RecordProcessor processor;

    processor.addRecord({1, 100.0, RecordStatus::Valid});
    processor.addRecord({2, 200.0, RecordStatus::Valid});

    assert(processor.total() == 300.0);
    assert(processor.average() == 150.0);
    assert(processor.above(150.0).size() == 1);

    assert(calculateTotal(std::vector<int>{1, 2, 3}) == 6.0);

    try {
        NumericRange invalid(1, 10, 0);
        (void)invalid;
        assert(false);
    } catch (const std::invalid_argument&) {
    }

    try {
        processor.addRecord({1, 500.0, RecordStatus::Valid});
        assert(false);
    } catch (const std::invalid_argument&) {
    }

    std::cout << "\nAll C++17 tests passed.\n";
}

// ---------------------------------------------------------
// 12. MAIN
// ---------------------------------------------------------

int main() {
    try {
        demonstrateFundamentals();

        std::cout << "\n--- Custom Range ---\n";
        displayRange(
            NumericRange(1, 11, 2).begin(),
            NumericRange(1, 11, 2).end()
        );

        std::cout << "\n--- Fibonacci ---\n";

        FibonacciIterator fibonacci(10);

        while (auto value = fibonacci.next()) {
            std::cout << *value << " ";
        }

        std::cout << "\n\n--- Pipeline ---\n";

        auto pipeline = Pipeline<int>({1, 2, 3, 4, 5, 6, 7, 8})
            .filter([](int value) {
                return value % 2 == 0;
            })
            .map([](int value) {
                return value * value;
            })
            .take(3);

        displayRange(
            pipeline.collect().begin(),
            pipeline.collect().end()
        );

        std::cout << "\n--- Record Processing ---\n";

        RecordProcessor processor;

        processor.addRecord({101, 250.0, RecordStatus::Valid});
        processor.addRecord({102, 350.0, RecordStatus::Valid});
        processor.addRecord({103, 450.0, RecordStatus::Processed});

        std::cout << "Total: " << processor.total() << "\n";
        std::cout << "Average: " << processor.average() << "\n";
        std::cout << "Above 300: " << processor.above(300).size() << "\n";

        runTests();
        benchmark();

    } catch (const std::exception& error) {
        std::cerr << "Execution error: " << error.what() << "\n";
        return 1;
    }

    return 0;
}
