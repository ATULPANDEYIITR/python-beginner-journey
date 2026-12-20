// Day 110: Unit testing with a small C++17 test harness.
// Compile: g++ -std=c++17 -Wall -Wextra -pedantic file.cpp -o day110
//
// The same concepts as unittest are represented by fixtures, test functions,
// equality checks, and expected-exception assertions.

#include <cmath>
#include <functional>
#include <iostream>
#include <map>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

class ShoppingCart {
    struct Item { double price; int quantity; };
    std::map<std::string, Item> items_;

public:
    void addItem(const std::string& name, double price, int quantity = 1) {
        if (name.empty()) throw std::invalid_argument("empty item name");
        if (!std::isfinite(price) || price < 0) {
            throw std::invalid_argument("invalid unit price");
        }
        if (quantity <= 0) throw std::invalid_argument("invalid quantity");

        auto found = items_.find(name);
        if (found != items_.end() && found->second.price != price) {
            throw std::invalid_argument("conflicting unit price");
        }
        if (found == items_.end()) items_[name] = {price, quantity};
        else found->second.quantity += quantity;
    }

    void removeItem(const std::string& name) {
        if (items_.erase(name) == 0) throw std::out_of_range("item not found");
    }

    int itemCount() const {
        int count = 0;
        for (const auto& entry : items_) count += entry.second.quantity;
        return count;
    }

    double subtotal() const {
        double total = 0.0;
        for (const auto& entry : items_) {
            total += entry.second.price * entry.second.quantity;
        }
        return std::round(total * 100.0) / 100.0;
    }
};

void require(bool condition, const std::string& message) {
    if (!condition) throw std::runtime_error(message);
}

template <typename Exception, typename Action>
void requireThrows(Action action) {
    try { action(); }
    catch (const Exception&) { return; }
    throw std::runtime_error("expected exception was not thrown");
}

struct TestCase {
    std::string name;
    std::function<void()> run;
};

int main() {
    std::vector<TestCase> tests{
        {"add item", [] {
            ShoppingCart cart; // fixture
            cart.addItem("Notebook", 50, 2);
            cart.addItem("Pen", 10, 3);
            require(cart.itemCount() == 5, "wrong item count");
            require(cart.subtotal() == 130, "wrong subtotal");
        }},
        {"combine quantity", [] {
            ShoppingCart cart;
            cart.addItem("Notebook", 50, 2);
            cart.addItem("Notebook", 50, 1);
            require(cart.itemCount() == 3, "quantity not combined");
        }},
        {"remove and missing item", [] {
            ShoppingCart cart;
            cart.addItem("Notebook", 50, 2);
            cart.removeItem("Notebook");
            require(cart.itemCount() == 0, "cart should be empty");
            requireThrows<std::out_of_range>(
                [&] { cart.removeItem("missing"); }
            );
        }},
        {"invalid quantity and conflicting price", [] {
            ShoppingCart cart;
            requireThrows<std::invalid_argument>(
                [&] { cart.addItem("Pen", 10, 0); }
            );
            cart.addItem("Notebook", 50, 2);
            requireThrows<std::invalid_argument>(
                [&] { cart.addItem("Notebook", 55, 1); }
            );
            require(cart.itemCount() == 2, "failed write changed state");
        }}
    };

    int passed = 0, failed = 0;
    for (const auto& test : tests) {
        try {
            test.run();
            ++passed;
            std::cout << "PASS: " << test.name << '\n';
        } catch (const std::exception& error) {
            ++failed;
            std::cerr << "FAIL: " << test.name << " - " << error.what() << '\n';
        }
    }
    std::cout << "\nSummary: " << passed << " passed, "
              << failed << " failed\n";
    return failed == 0 ? 0 : 1;
}
