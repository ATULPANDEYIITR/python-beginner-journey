// Day 112: Mocking, debugging, and logging in C++17.
// Compile: g++ -std=c++17 -Wall -Wextra -pedantic file.cpp -o day112
//
// Interface-based dependency injection allows a fake repository to be used
// in a unit test. The Logger writes levels to stderr for diagnostic context.

#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>

class Logger {
public:
    void debug(const std::string& message) const {
        std::cerr << "[DEBUG] " << message << '\n';
    }
    void info(const std::string& message) const {
        std::cerr << "[INFO] " << message << '\n';
    }
    void error(const std::string& message) const {
        std::cerr << "[ERROR] " << message << '\n';
    }
};

class InventoryRepository {
public:
    virtual ~InventoryRepository() = default;
    virtual int available(const std::string& sku) = 0;
};

class FakeInventoryRepository final : public InventoryRepository {
    int stock_;
public:
    std::vector<std::string> calls;
    explicit FakeInventoryRepository(int stock) : stock_(stock) {}

    int available(const std::string& sku) override {
        calls.push_back(sku);
        if (stock_ == -1) throw std::runtime_error("simulated repository failure");
        return stock_;
    }
};

bool reserveStock(
    InventoryRepository& repository,
    const std::string& sku,
    int quantity,
    const Logger& logger
) {
    if (sku.empty()) throw std::invalid_argument("SKU cannot be empty");
    if (quantity <= 0) throw std::invalid_argument("quantity must be positive");

    logger.debug("Checking stock for " + sku);
    const int stock = repository.available(sku);
    if (stock < 0) throw std::runtime_error("invalid stock count");
    if (stock < quantity) {
        logger.info("Insufficient stock for " + sku);
        return false;
    }

    logger.info("Reservation accepted for " + sku);
    return true;
}

int main() {
    try {
        Logger logger;
        FakeInventoryRepository available(8);
        if (!reserveStock(available, "BOOK-01", 3, logger)) {
            throw std::runtime_error("expected reservation to succeed");
        }
        if (available.calls != std::vector<std::string>{"BOOK-01"}) {
            throw std::runtime_error("unexpected repository call history");
        }

        FakeInventoryRepository lowStock(2);
        if (reserveStock(lowStock, "BOOK-01", 3, logger)) {
            throw std::runtime_error("low stock should not be reserved");
        }

        FakeInventoryRepository failing(-1);
        try {
            (void)reserveStock(failing, "BOOK-01", 1, logger);
            throw std::runtime_error("expected repository failure");
        } catch (const std::runtime_error& error) {
            logger.error(std::string("Expected failure captured: ") + error.what());
        }

        std::cout << "All Day 112 checks passed.\n";
    } catch (const std::exception& error) {
        std::cerr << "Test failure: " << error.what() << '\n';
        return 1;
    }
    return 0;
}
