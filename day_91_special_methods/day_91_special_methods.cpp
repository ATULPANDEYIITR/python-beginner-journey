/*
 * SPECIAL METHODS IN C++17
 *
 * Demonstrates:
 * - Constructors and destructors
 * - Copy and move semantics
 * - Operator overloading
 * - Comparison operators
 * - Conversion operators
 * - Function-call operator
 * - Subscript operator
 * - Stream insertion and extraction
 * - RAII resource management
 * - Custom iterators
 * - Exception safety
 */

#include <algorithm>
#include <cassert>
#include <cmath>
#include <iomanip>
#include <iostream>
#include <map>
#include <memory>
#include <numeric>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

class DomainError : public std::runtime_error {
public:
    explicit DomainError(const std::string& message)
        : std::runtime_error(message) {}
};

class Money {
private:
    long long minorUnits_;
    std::string currency_;

    void validateCurrency(const Money& other) const {
        if (currency_ != other.currency_) {
            throw DomainError("Currency mismatch.");
        }
    }

public:
    explicit Money(double amount = 0.0,
                   std::string currency = "INR")
        : minorUnits_(0), currency_(std::move(currency)) {

        if (!std::isfinite(amount)) {
            throw std::invalid_argument("Amount must be finite.");
        }

        if (currency_.size() != 3) {
            throw std::invalid_argument("Invalid currency.");
        }

        minorUnits_ = std::llround(amount * 100.0);
    }

    Money(const Money& other) = default;

    Money(Money&& other) noexcept
        : minorUnits_(other.minorUnits_),
          currency_(std::move(other.currency_)) {
        other.minorUnits_ = 0;
    }

    Money& operator=(const Money& other) = default;

    Money& operator=(Money&& other) noexcept {
        if (this != &other) {
            minorUnits_ = other.minorUnits_;
            currency_ = std::move(other.currency_);
            other.minorUnits_ = 0;
        }
        return *this;
    }

    ~Money() = default;

    Money operator+(const Money& other) const {
        validateCurrency(other);
        return Money(
            static_cast<double>(minorUnits_ + other.minorUnits_) / 100.0,
            currency_
        );
    }

    Money operator-(const Money& other) const {
        validateCurrency(other);
        return Money(
            static_cast<double>(minorUnits_ - other.minorUnits_) / 100.0,
            currency_
        );
    }

    Money operator*(double factor) const {
        if (!std::isfinite(factor)) {
            throw std::invalid_argument("Invalid multiplier.");
        }

        return Money(
            static_cast<double>(minorUnits_) * factor / 100.0,
            currency_
        );
    }

    Money operator-() const {
        return Money(
            -static_cast<double>(minorUnits_) / 100.0,
            currency_
        );
    }

    bool operator==(const Money& other) const {
        return minorUnits_ == other.minorUnits_ &&
               currency_ == other.currency_;
    }

    bool operator!=(const Money& other) const {
        return !(*this == other);
    }

    bool operator<(const Money& other) const {
        validateCurrency(other);
        return minorUnits_ < other.minorUnits_;
    }

    bool operator>(const Money& other) const {
        return other < *this;
    }

    explicit operator double() const {
        return static_cast<double>(minorUnits_) / 100.0;
    }

    friend std::ostream& operator<<(
        std::ostream& output,
        const Money& money
    ) {
        output << money.currency_ << " "
               << std::fixed << std::setprecision(2)
               << static_cast<double>(money.minorUnits_) / 100.0;
        return output;
    }
};

class Inventory {
private:
    std::map<std::string, int> items_;

public:
    Inventory() = default;

    void set(const std::string& name, int quantity) {
        if (name.empty()) {
            throw std::invalid_argument("Empty item name.");
        }

        if (quantity < 0) {
            throw std::invalid_argument("Negative quantity.");
        }

        items_[name] = quantity;
    }

    int operator[](const std::string& name) const {
        auto iterator = items_.find(name);

        if (iterator == items_.end()) {
            throw std::out_of_range("Item not found.");
        }

        return iterator->second;
    }

    bool contains(const std::string& name) const {
        return items_.find(name) != items_.end();
    }

    std::size_t size() const {
        return items_.size();
    }

    int totalUnits() const {
        return std::accumulate(
            items_.begin(),
            items_.end(),
            0,
            [](int total, const auto& entry) {
                return total + entry.second;
            }
        );
    }

    Inventory operator+(const Inventory& other) const {
        Inventory result = *this;

        for (const auto& [name, quantity] : other.items_) {
            result.items_[name] += quantity;
        }

        return result;
    }

    friend std::ostream& operator<<(
        std::ostream& output,
        const Inventory& inventory
    ) {
        for (const auto& [name, quantity] : inventory.items_) {
            output << name << ": " << quantity << '\n';
        }

        return output;
    }

    auto begin() const {
        return items_.begin();
    }

    auto end() const {
        return items_.end();
    }
};

class DiscountPolicy {
private:
    double percentage_;

public:
    explicit DiscountPolicy(double percentage)
        : percentage_(percentage) {

        if (!std::isfinite(percentage_) ||
            percentage_ < 0 ||
            percentage_ > 100) {
            throw std::invalid_argument("Invalid discount.");
        }
    }

    Money operator()(const Money& price) const {
        return price * (1.0 - percentage_ / 100.0);
    }
};

class NumberCollection {
private:
    std::vector<int> values_;

public:
    explicit NumberCollection(std::vector<int> values)
        : values_(std::move(values)) {}

    int& operator[](std::size_t index) {
        return values_.at(index);
    }

    const int& operator[](std::size_t index) const {
        return values_.at(index);
    }

    std::size_t size() const {
        return values_.size();
    }

    auto begin() {
        return values_.begin();
    }

    auto end() {
        return values_.end();
    }

    auto begin() const {
        return values_.begin();
    }

    auto end() const {
        return values_.end();
    }
};

class Transaction {
private:
    Money balance_;
    Money original_;
    bool committed_ = false;

public:
    explicit Transaction(Money balance)
        : balance_(balance), original_(std::move(balance)) {}

    Transaction(const Transaction&) = delete;
    Transaction& operator=(const Transaction&) = delete;

    Transaction(Transaction&&) = delete;
    Transaction& operator=(Transaction&&) = delete;

    void debit(const Money& amount) {
        if (amount < Money(0, amountCurrency())) {
            throw DomainError("Negative debit.");
        }

        if (balance_ < amount) {
            throw DomainError("Insufficient balance.");
        }

        balance_ = balance_ - amount;
    }

    void credit(const Money& amount) {
        if (amount < Money(0, amountCurrency())) {
            throw DomainError("Negative credit.");
        }

        balance_ = balance_ + amount;
    }

    void commit() {
        committed_ = true;
    }

    const Money& balance() const {
        return balance_;
    }

    std::string amountCurrency() const {
        std::string value;
        std::ostringstream output;
        output << balance_;
        value = output.str().substr(0, 3);
        return value;
    }

    ~Transaction() {
        if (!committed_) {
            balance_ = original_;
        }
    }
};

class ResourceGuard {
private:
    std::string resource_;
    bool active_ = true;

public:
    explicit ResourceGuard(std::string resource)
        : resource_(std::move(resource)) {
        std::cout << "Acquired: " << resource_ << '\n';
    }

    ResourceGuard(const ResourceGuard&) = delete;
    ResourceGuard& operator=(const ResourceGuard&) = delete;

    ResourceGuard(ResourceGuard&& other) noexcept
        : resource_(std::move(other.resource_)),
          active_(other.active_) {
        other.active_ = false;
    }

    void close() {
        if (active_) {
            std::cout << "Released: " << resource_ << '\n';
            active_ = false;
        }
    }

    ~ResourceGuard() {
        close();
    }
};

void runTests() {
    Money first(1000);
    Money second(500);

    assert(first + second == Money(1500));
    assert(first - second == Money(500));
    assert(first * 2 == Money(2000));
    assert(first > second);
    assert(-second == Money(-500));

    Inventory a;
    a.set("Laptop", 5);
    a.set("Mouse", 10);

    Inventory b;
    b.set("Laptop", 2);
    b.set("Keyboard", 4);

    Inventory merged = a + b;

    assert(merged["Laptop"] == 7);
    assert(merged.totalUnits() == 21);
    assert(merged.contains("Mouse"));

    DiscountPolicy policy(10);
    assert(policy(Money(1000)) == Money(900));

    NumberCollection numbers({10, 20, 30});
    numbers[1] = 25;
    assert(numbers[1] == 25);

    bool failed = false;

    try {
        Money invalid(100, "USD");
        (void)(first + invalid);
    } catch (const DomainError&) {
        failed = true;
    }

    assert(failed);
    std::cout << "All C++17 special-method tests passed.\n";
}

int main() {
    try {
        runTests();

        std::cout << "\nSPECIAL METHODS DEMONSTRATION\n";

        Money price(2500.75);
        std::cout << "Stream insertion: " << price << '\n';

        double numericPrice = static_cast<double>(price);
        std::cout << "Conversion operator: "
                  << numericPrice << '\n';

        Inventory inventory;
        inventory.set("Laptop", 5);
        inventory.set("Monitor", 3);

        std::cout << "\nInventory:\n" << inventory;

        std::cout << "Total units: "
                  << inventory.totalUnits() << '\n';

        DiscountPolicy discount(15);
        std::cout << "Discounted price: "
                  << discount(price) << '\n';

        NumberCollection values({1, 2, 3, 4, 5});

        std::cout << "Range-based iteration: ";

        for (const int value : values) {
            std::cout << value << ' ';
        }

        std::cout << '\n';

        {
            ResourceGuard connection("Database connection");
            ResourceGuard moved(std::move(connection));
        }

        {
            Transaction transaction(Money(5000));
            transaction.debit(Money(1000));
            transaction.credit(Money(250));
            transaction.commit();

            std::cout << "Transaction balance: "
                      << transaction.balance() << '\n';
        }

        try {
            Inventory invalid;
            invalid.set("Laptop", -5);
        } catch (const std::invalid_argument& error) {
            std::cout << "Expected validation error: "
                      << error.what() << '\n';
        }

    } catch (const std::exception& error) {
        std::cerr << "Application failure: "
                  << error.what() << '\n';
        return 1;
    }

    return 0;
}
