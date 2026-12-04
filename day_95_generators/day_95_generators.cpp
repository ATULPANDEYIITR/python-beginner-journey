#include <algorithm>
#include <cmath>
#include <cstdint>
#include <exception>
#include <functional>
#include <iostream>
#include <limits>
#include <optional>
#include <stdexcept>
#include <string>
#include <unordered_set>
#include <utility>
#include <vector>

using namespace std;

// ---------------------------------------------------------
// 1. Domain model
// ---------------------------------------------------------

struct Transaction {
    uint64_t id;
    double amount;
    string category;

    void validate() const {
        if (id == 0) {
            throw invalid_argument("Transaction ID must be positive");
        }

        if (!isfinite(amount) || amount < 0) {
            throw invalid_argument("Invalid transaction amount");
        }

        if (category.empty()) {
            throw invalid_argument("Category cannot be empty");
        }
    }
};

// ---------------------------------------------------------
// 2. State-machine generator
//
// C++17 has no native coroutine generators.
// This implementation uses an explicit iterator state.
// ---------------------------------------------------------

class IntegerGenerator {
private:
    int current_;
    int limit_;

public:
    class Iterator {
    private:
        int current_;
        int limit_;
        bool finished_;

    public:
        Iterator(int current, int limit)
            : current_(current),
              limit_(limit),
              finished_(current > limit) {}

        int operator*() const {
            if (finished_) {
                throw logic_error("Cannot dereference finished iterator");
            }

            return current_;
        }

        Iterator& operator++() {
            if (!finished_) {
                if (current_ == limit_ ||
                    current_ == numeric_limits<int>::max()) {
                    finished_ = true;
                } else {
                    ++current_;
                }
            }

            return *this;
        }

        bool operator!=(const Iterator& other) const {
            return finished_ != other.finished_ ||
                   (!finished_ && current_ != other.current_);
        }
    };

    IntegerGenerator(int start, int limit)
        : current_(start), limit_(limit) {
        if (limit < start) {
            throw invalid_argument("Limit must not be less than start");
        }
    }

    Iterator begin() const {
        return Iterator(current_, limit_);
    }

    Iterator end() const {
        return Iterator(0, -1);
    }
};

// ---------------------------------------------------------
// 3. Lazy Fibonacci iterator
// ---------------------------------------------------------

class FibonacciGenerator {
private:
    size_t count_;

public:
    explicit FibonacciGenerator(size_t count)
        : count_(count) {}

    class Iterator {
    private:
        uint64_t previous_ = 0;
        uint64_t current_ = 1;
        size_t index_ = 0;
        size_t limit_;

    public:
        explicit Iterator(size_t limit) : limit_(limit) {}

        uint64_t operator*() const {
            if (index_ >= limit_) {
                throw logic_error("Fibonacci iterator exhausted");
            }

            return previous_;
        }

        Iterator& operator++() {
            if (index_ < limit_) {
                if (numeric_limits<uint64_t>::max() - previous_ < current_) {
                    throw overflow_error("Fibonacci integer overflow");
                }

                uint64_t next = previous_ + current_;
                previous_ = current_;
                current_ = next;
                ++index_;
            }

            return *this;
        }

        bool operator!=(const Iterator& other) const {
            return index_ != other.index_ ||
                   limit_ != other.limit_;
        }
    };

    Iterator begin() const {
        return Iterator(count_);
    }

    Iterator end() const {
        Iterator result(count_);
        for (size_t i = 0; i < count_; ++i) {
            ++result;
        }
        return result;
    }
};

// ---------------------------------------------------------
// 4. Lazy prime-number generator
// ---------------------------------------------------------

class PrimeGenerator {
private:
    size_t count_;

public:
    explicit PrimeGenerator(size_t count) : count_(count) {}

    vector<uint64_t> generate() const {
        vector<uint64_t> primes;
        uint64_t candidate = 2;

        while (primes.size() < count_) {
            bool prime = true;

            for (uint64_t divisor : primes) {
                if (divisor > candidate / divisor) {
                    break;
                }

                if (candidate % divisor == 0) {
                    prime = false;
                    break;
                }
            }

            if (prime) {
                primes.push_back(candidate);
            }

            if (candidate == numeric_limits<uint64_t>::max()) {
                throw overflow_error("Prime candidate overflow");
            }

            ++candidate;
        }

        return primes;
    }
};

// ---------------------------------------------------------
// 5. Lazy map and filter pipeline
// ---------------------------------------------------------

template <typename InputIterator, typename Predicate, typename Transform>
vector<double> processTransactions(
    InputIterator begin,
    InputIterator end,
    Predicate predicate,
    Transform transform
) {
    vector<double> results;

    for (auto iterator = begin; iterator != end; ++iterator) {
        const Transaction& transaction = *iterator;
        transaction.validate();

        if (predicate(transaction)) {
            results.push_back(transform(transaction));
        }
    }

    return results;
}

// ---------------------------------------------------------
// 6. Bounded batch processing
// ---------------------------------------------------------

template <typename T>
vector<vector<T>> createBatches(
    const vector<T>& values,
    size_t batchSize
) {
    if (batchSize == 0) {
        throw invalid_argument("Batch size must be positive");
    }

    vector<vector<T>> result;

    for (size_t start = 0; start < values.size(); start += batchSize) {
        size_t finish = min(values.size(), start + batchSize);

        result.emplace_back(
            values.begin() + static_cast<ptrdiff_t>(start),
            values.begin() + static_cast<ptrdiff_t>(finish)
        );
    }

    return result;
}

// ---------------------------------------------------------
// 7. Pull-based stream consumer
// ---------------------------------------------------------

template <typename T>
class PullStream {
private:
    vector<T> data_;
    size_t position_ = 0;

public:
    explicit PullStream(vector<T> data)
        : data_(move(data)) {}

    optional<T> next() {
        if (position_ >= data_.size()) {
            return nullopt;
        }

        return data_[position_++];
    }

    size_t remaining() const {
        return data_.size() - position_;
    }
};

// ---------------------------------------------------------
// 8. Generator pipeline over repository transactions
// ---------------------------------------------------------

vector<Transaction> buildSampleTransactions() {
    return {
        {1, 1500.0, "Cloud"},
        {2, 250.0, "Software"},
        {3, 5000.0, "Security"},
        {4, 1200.0, "Research"},
        {5, 800.0, "Cloud"}
    };
}

// ---------------------------------------------------------
// 9. Tests
// ---------------------------------------------------------

void runTests() {
    vector<int> numbers;

    for (int value : IntegerGenerator(1, 5)) {
        numbers.push_back(value);
    }

    if (numbers != vector<int>({1, 2, 3, 4, 5})) {
        throw runtime_error("Integer generator test failed");
    }

    vector<uint64_t> fibonacciValues;

    for (uint64_t value : FibonacciGenerator(7)) {
        fibonacciValues.push_back(value);
    }

    if (fibonacciValues != vector<uint64_t>({
        0, 1, 1, 2, 3, 5, 8
    })) {
        throw runtime_error("Fibonacci test failed");
    }

    auto primes = PrimeGenerator(6).generate();

    if (primes != vector<uint64_t>({
        2, 3, 5, 7, 11, 13
    })) {
        throw runtime_error("Prime generator test failed");
    }

    auto batches = createBatches(vector<int>{1, 2, 3, 4, 5}, 2);

    if (batches.size() != 3 ||
        batches[2] != vector<int>{5}) {
        throw runtime_error("Batch test failed");
    }

    bool rejected = false;

    try {
        createBatches(vector<int>{1, 2}, 0);
    } catch (const invalid_argument&) {
        rejected = true;
    }

    if (!rejected) {
        throw runtime_error("Invalid batch size was accepted");
    }

    PullStream<int> stream({10, 20});

    if (stream.next() != optional<int>(10) ||
        stream.next() != optional<int>(20) ||
        stream.next().has_value()) {
        throw runtime_error("Pull stream test failed");
    }

    rejected = false;

    try {
        Transaction invalid{0, -100.0, ""};
        invalid.validate();
    } catch (const invalid_argument&) {
        rejected = true;
    }

    if (!rejected) {
        throw runtime_error("Invalid transaction was accepted");
    }

    cout << "All C++17 generator tests passed.\n";
}

// ---------------------------------------------------------
// 10. Application
// ---------------------------------------------------------

int main() {
    try {
        cout << "1. Integer generator:\n";

        for (int value : IntegerGenerator(1, 5)) {
            cout << value << " ";
        }

        cout << "\n\n2. Fibonacci generator:\n";

        for (uint64_t value : FibonacciGenerator(10)) {
            cout << value << " ";
        }

        cout << "\n\n3. Prime numbers:\n";

        for (uint64_t value : PrimeGenerator(10).generate()) {
            cout << value << " ";
        }

        cout << "\n\n4. Transaction processing:\n";

        const auto transactions = buildSampleTransactions();

        const auto results = processTransactions(
            transactions.begin(),
            transactions.end(),
            [](const Transaction& transaction) {
                return transaction.amount >= 1000.0;
            },
            [](const Transaction& transaction) {
                return transaction.amount * 1.18;
            }
        );

        for (double amount : results) {
            cout << "Tax-inclusive amount: " << amount << "\n";
        }

        cout << "\n5. Batch processing:\n";

        const auto batches = createBatches(
            vector<int>{1, 2, 3, 4, 5, 6, 7},
            3
        );

        for (const auto& batch : batches) {
            cout << "[ ";

            for (int value : batch) {
                cout << value << " ";
            }

            cout << "]\n";
        }

        cout << "\n6. Pull-based consumption:\n";

        PullStream<string> stream({
            "Read record",
            "Validate record",
            "Process record",
            "Commit result"
        });

        while (auto item = stream.next()) {
            cout << *item << "\n";
        }

        cout << "\n7. Running tests:\n";
        runTests();

    } catch (const exception& error) {
        cerr << "Execution error: " << error.what() << "\n";
        return 1;
    }

    return 0;
}
