#include <algorithm>
#include <cassert>
#include <cmath>
#include <cstddef>
#include <exception>
#include <functional>
#include <iostream>
#include <iterator>
#include <limits>
#include <numeric>
#include <optional>
#include <stdexcept>
#include <string>
#include <type_traits>
#include <utility>
#include <vector>

/*
 * ITERATORS IN C++17
 *
 * Covers:
 * - Iterator categories
 * - Input and output iterators
 * - Forward and bidirectional iterators
 * - Random-access iterators
 * - Custom iterator classes
 * - Iterator traits
 * - STL algorithms
 * - Reverse iteration
 * - Iterator invalidation
 * - Lazy-style processing
 * - Repository-independent transaction processing
 * - Validation and testing
 */

// ============================================================
// 1. DOMAIN MODEL
// ============================================================

struct Transaction {
    int id;
    double amount;
    std::string category;
};

// ============================================================
// 2. CUSTOM FORWARD ITERATOR
// ============================================================

class IntegerRange {
public:
    class Iterator {
    private:
        int current_;
        int stop_;
        int step_;

    public:
        using iterator_category = std::forward_iterator_tag;
        using value_type = int;
        using difference_type = std::ptrdiff_t;
        using pointer = const int*;
        using reference = int;

        Iterator(int current, int stop, int step)
            : current_(current), stop_(stop), step_(step) {}

        int operator*() const {
            return current_;
        }

        Iterator& operator++() {
            current_ += step_;
            return *this;
        }

        Iterator operator++(int) {
            Iterator previous = *this;
            ++(*this);
            return previous;
        }

        bool operator==(const Iterator& other) const {
            return current_ == other.current_ &&
                   stop_ == other.stop_ &&
                   step_ == other.step_;
        }

        bool operator!=(const Iterator& other) const {
            return !(*this == other);
        }
    };

private:
    int start_;
    int stop_;
    int step_;

public:
    IntegerRange(int start, int stop, int step = 1)
        : start_(start), stop_(stop), step_(step) {
        if (step == 0) {
            throw std::invalid_argument("Step cannot be zero");
        }

        if ((step > 0 && start > stop) ||
            (step < 0 && start < stop)) {
            throw std::invalid_argument("Invalid range direction");
        }
    }

    Iterator begin() const {
        return Iterator(start_, stop_, step_);
    }

    Iterator end() const {
        return Iterator(stop_, stop_, step_);
    }
};

// ============================================================
// 3. INPUT ITERATOR: STREAM-LIKE SOURCE
// ============================================================

class VectorInputIterator {
private:
    const std::vector<int>* values_;
    std::size_t index_;

public:
    using iterator_category = std::input_iterator_tag;
    using value_type = int;
    using difference_type = std::ptrdiff_t;
    using pointer = const int*;
    using reference = const int&;

    VectorInputIterator(
        const std::vector<int>* values,
        std::size_t index
    ) : values_(values), index_(index) {}

    reference operator*() const {
        if (values_ == nullptr || index_ >= values_->size()) {
            throw std::out_of_range("Cannot dereference end iterator");
        }

        return (*values_)[index_];
    }

    VectorInputIterator& operator++() {
        ++index_;
        return *this;
    }

    VectorInputIterator operator++(int) {
        VectorInputIterator previous = *this;
        ++(*this);
        return previous;
    }

    bool operator==(const VectorInputIterator& other) const {
        return values_ == other.values_ && index_ == other.index_;
    }

    bool operator!=(const VectorInputIterator& other) const {
        return !(*this == other);
    }
};

// ============================================================
// 4. TRANSACTION FILTERING
// ============================================================

class TransactionFilter {
private:
    const std::vector<Transaction>* transactions_;
    double threshold_;

public:
    class Iterator {
    private:
        const std::vector<Transaction>* transactions_;
        std::size_t index_;
        double threshold_;

        void advanceToMatch() {
            while (
                index_ < transactions_->size() &&
                (*transactions_)[index_].amount < threshold_
            ) {
                ++index_;
            }
        }

    public:
        using iterator_category = std::forward_iterator_tag;
        using value_type = Transaction;
        using difference_type = std::ptrdiff_t;
        using pointer = const Transaction*;
        using reference = const Transaction&;

        Iterator(
            const std::vector<Transaction>* transactions,
            std::size_t index,
            double threshold
        )
            : transactions_(transactions),
              index_(index),
              threshold_(threshold) {
            advanceToMatch();
        }

        reference operator*() const {
            if (index_ >= transactions_->size()) {
                throw std::out_of_range("End iterator dereferenced");
            }

            return (*transactions_)[index_];
        }

        pointer operator->() const {
            return &(**this);
        }

        Iterator& operator++() {
            if (index_ < transactions_->size()) {
                ++index_;
                advanceToMatch();
            }

            return *this;
        }

        Iterator operator++(int) {
            Iterator previous = *this;
            ++(*this);
            return previous;
        }

        bool operator==(const Iterator& other) const {
            return transactions_ == other.transactions_ &&
                   index_ == other.index_;
        }

        bool operator!=(const Iterator& other) const {
            return !(*this == other);
        }
    };

    TransactionFilter(
        const std::vector<Transaction>& transactions,
        double threshold
    )
        : transactions_(&transactions), threshold_(threshold) {
        if (!std::isfinite(threshold)) {
            throw std::invalid_argument("Threshold must be finite");
        }

        for (const auto& transaction : transactions) {
            if (!std::isfinite(transaction.amount)) {
                throw std::invalid_argument(
                    "Transaction amount must be finite"
                );
            }
        }
    }

    Iterator begin() const {
        return Iterator(transactions_, 0, threshold_);
    }

    Iterator end() const {
        return Iterator(
            transactions_,
            transactions_->size(),
            threshold_
        );
    }
};

// ============================================================
// 5. RANDOM ACCESS ITERATION
// ============================================================

void demonstrateRandomAccess() {
    std::cout << "\n5. RANDOM ACCESS ITERATION\n";

    std::vector<int> numbers{10, 20, 30, 40, 50};

    auto first = numbers.begin();
    auto last = numbers.end();

    std::cout << "Distance: "
              << std::distance(first, last) << '\n';

    std::cout << "Third element: "
              << *(first + 2) << '\n';

    std::sort(numbers.begin(), numbers.end(), std::greater<int>());

    for (int value : numbers) {
        std::cout << value << ' ';
    }

    std::cout << '\n';
}

// ============================================================
// 6. BIDIRECTIONAL ITERATION
// ============================================================

void demonstrateBidirectional() {
    std::cout << "\n6. BIDIRECTIONAL ITERATION\n";

    std::vector<int> values{1, 2, 3, 4, 5};

    auto position = values.end();

    while (position != values.begin()) {
        --position;
        std::cout << *position << ' ';
    }

    std::cout << '\n';
}

// ============================================================
// 7. REVERSE ITERATORS
// ============================================================

void demonstrateReverseIterators() {
    std::cout << "\n7. REVERSE ITERATORS\n";

    std::vector<std::string> languages{
        "Python", "JavaScript", "C++", "Java"
    };

    for (
        auto iterator = languages.rbegin();
        iterator != languages.rend();
        ++iterator
    ) {
        std::cout << *iterator << '\n';
    }
}

// ============================================================
// 8. ITERATOR TRAITS
// ============================================================

template <typename Iterator>
void inspectIterator(const Iterator& iterator) {
    using Category =
        typename std::iterator_traits<Iterator>::iterator_category;

    std::cout << "\n8. ITERATOR TRAITS\n";

    if constexpr (
        std::is_base_of<
            std::random_access_iterator_tag,
            Category
        >::value
    ) {
        std::cout << "Random-access iterator\n";
    } else if constexpr (
        std::is_base_of<
            std::bidirectional_iterator_tag,
            Category
        >::value
    ) {
        std::cout << "Bidirectional iterator\n";
    } else if constexpr (
        std::is_base_of<
            std::forward_iterator_tag,
            Category
        >::value
    ) {
        std::cout << "Forward iterator\n";
    } else if constexpr (
        std::is_base_of<
            std::input_iterator_tag,
            Category
        >::value
    ) {
        std::cout << "Input iterator\n";
    }
}

// ============================================================
// 9. STL ALGORITHM PROCESSING
// ============================================================

void demonstrateAlgorithms() {
    std::cout << "\n9. STL ALGORITHMS\n";

    std::vector<int> values{5, 10, 15, 20, 25};

    int total = std::accumulate(
        values.begin(),
        values.end(),
        0
    );

    auto found = std::find(
        values.begin(),
        values.end(),
        15
    );

    std::size_t evenCount = static_cast<std::size_t>(
        std::count_if(
            values.begin(),
            values.end(),
            [](int value) {
                return value % 2 == 0;
            }
        )
    );

    std::cout << "Sum: " << total << '\n';
    std::cout << "Found 15: "
              << (found != values.end()) << '\n';
    std::cout << "Even values: " << evenCount << '\n';
}

// ============================================================
// 10. TRANSACTION GOVERNANCE
// ============================================================

void demonstrateTransactions() {
    std::cout << "\n10. TRANSACTION ITERATION\n";

    std::vector<Transaction> transactions{
        {101, 250.0, "Software"},
        {102, 1500.0, "Infrastructure"},
        {103, 75.0, "Office"},
        {104, 3500.0, "Security"}
    };

    TransactionFilter filtered(transactions, 500.0);

    double total = 0.0;
    std::size_t count = 0;

    for (const Transaction& transaction : filtered) {
        std::cout
            << transaction.id << " "
            << transaction.category << " "
            << transaction.amount << '\n';

        total += transaction.amount;
        ++count;
    }

    std::cout << "Qualified transactions: "
              << count << '\n';

    std::cout << "Qualified total: "
              << total << '\n';
}

// ============================================================
// 11. INPUT ITERATOR EXAMPLE
// ============================================================

void demonstrateInputIterator() {
    std::cout << "\n11. INPUT ITERATOR\n";

    const std::vector<int> source{10, 20, 30, 40};

    VectorInputIterator first(&source, 0);
    VectorInputIterator last(&source, source.size());

    int total = 0;

    for (; first != last; ++first) {
        total += *first;
    }

    std::cout << "Input iterator total: " << total << '\n';
}

// ============================================================
// 12. ITERATOR INVALIDATION
// ============================================================

void demonstrateIteratorInvalidation() {
    std::cout << "\n12. ITERATOR INVALIDATION\n";

    std::vector<int> values{1, 2, 3};

    // Erase invalidates iterators at and after the erased position.
    // Reassign the iterator returned by erase.

    auto position = values.begin() + 1;

    position = values.erase(position);

    std::cout << "Remaining values: ";

    for (int value : values) {
        std::cout << value << ' ';
    }

    std::cout << "\nNext valid value: " << *position << '\n';
}

// ============================================================
// 13. PERFORMANCE AND COMPLEXITY
// ============================================================

void demonstratePerformance() {
    std::cout << "\n13. PERFORMANCE\n";

    constexpr int count = 100000;

    std::vector<int> values;
    values.reserve(count);

    for (int number = 0; number < count; ++number) {
        values.push_back(number);
    }

    long long total = 0;

    for (auto iterator = values.cbegin();
         iterator != values.cend();
         ++iterator) {
        total += *iterator;
    }

    std::cout << "Elements processed: " << values.size() << '\n';
    std::cout << "Total: " << total << '\n';
}

// ============================================================
// 14. TESTING
// ============================================================

void runTests() {
    std::cout << "\n14. TESTS\n";

    std::vector<int> actual;

    for (int value : IntegerRange(1, 5)) {
        actual.push_back(value);
    }

    assert((actual == std::vector<int>{1, 2, 3, 4}));

    actual.clear();

    for (int value : IntegerRange(5, 0, -1)) {
        actual.push_back(value);
    }

    assert((actual == std::vector<int>{5, 4, 3, 2, 1}));

    std::vector<Transaction> transactions{
        {1, 100.0, "A"},
        {2, 900.0, "B"},
        {3, 1200.0, "C"}
    };

    TransactionFilter filtered(transactions, 500.0);

    std::size_t count = static_cast<std::size_t>(
        std::distance(filtered.begin(), filtered.end())
    );

    assert(count == 2);

    bool caught = false;

    try {
        IntegerRange invalid(1, 10, 0);
    } catch (const std::invalid_argument&) {
        caught = true;
    }

    assert(caught);

    std::cout << "All tests passed.\n";
}

// ============================================================
// 15. MAIN
// ============================================================

int main() {
    try {
        IntegerRange range(1, 6);

        std::cout << "1. CUSTOM FORWARD ITERATOR\n";

        for (int value : range) {
            std::cout << value << ' ';
        }

        std::cout << '\n';

        demonstrateRandomAccess();
        demonstrateBidirectional();
        demonstrateReverseIterators();

        inspectIterator(std::vector<int>{1, 2}.begin());

        demonstrateAlgorithms();
        demonstrateTransactions();
        demonstrateInputIterator();
        demonstrateIteratorInvalidation();
        demonstratePerformance();
        runTests();

    } catch (const std::exception& error) {
        std::cerr << "Execution failed: "
                  << error.what() << '\n';

        return 1;
    }

    return 0;
}
