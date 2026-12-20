// Day 108: Inheritance order, virtual dispatch, and accessor validation.
// Compile: g++ -std=c++17 -Wall -Wextra -pedantic file.cpp -o day108
//
// C++ does not use Python's C3 MRO or descriptor protocol. This program
// compares the ideas with base-class order, virtual dispatch, and controlled
// access to object state through setter/getter methods.

#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>
#include <utility>

class WorkflowBase {
public:
    virtual ~WorkflowBase() = default;

    virtual std::vector<std::string> execute() const {
        return {"base execution"};
    }
};

class AuditStep : public virtual WorkflowBase {
public:
    std::vector<std::string> execute() const override {
        auto result = WorkflowBase::execute();
        result.insert(result.begin(), "audit");
        return result;
    }
};

class ValidationStep : public virtual WorkflowBase {
public:
    std::vector<std::string> execute() const override {
        auto result = WorkflowBase::execute();
        result.insert(result.begin(), "validation");
        return result;
    }
};

// Virtual inheritance shares one WorkflowBase subobject in the diamond.
// A final class must define how its combined behaviour is resolved.
class DataPipeline : public AuditStep, public ValidationStep {
public:
    std::vector<std::string> execute() const override {
        auto result = AuditStep::execute();
        result.insert(result.begin(), "pipeline");
        return result;
    }
};

class Wallet {
private:
    std::string owner_;
    double balance_{0.0};

public:
    Wallet(std::string owner, double initialBalance)
        : owner_(std::move(owner)) {
        setBalance(initialBalance);
    }

    // A setter is an explicit validation boundary. Unlike a public field,
    // callers cannot bypass the positive-value rule.
    void setBalance(double value) {
        if (value <= 0.0) {
            throw std::invalid_argument("balance must be greater than zero");
        }
        balance_ = value;
    }

    double getBalance() const {
        return balance_;
    }

    const std::string& getOwner() const {
        return owner_;
    }
};

int main() {
    try {
        DataPipeline pipeline;
        const auto steps = pipeline.execute();

        std::cout << "INHERITANCE AND VIRTUAL DISPATCH\n";
        for (std::size_t index = 0; index < steps.size(); ++index) {
            if (index != 0) std::cout << " -> ";
            std::cout << steps[index];
        }
        std::cout << "\n";

        Wallet wallet("Asha", 2500.0);
        std::cout << "\nACCESSOR VALIDATION\n";
        std::cout << wallet.getOwner() << "'s balance: "
                  << wallet.getBalance() << "\n";

        wallet.setBalance(3200.0);
        std::cout << "Updated balance: " << wallet.getBalance() << "\n";

        try {
            wallet.setBalance(-10.0);
        } catch (const std::invalid_argument& error) {
            std::cout << "Rejected invalid balance: " << error.what() << "\n";
        }

        if (wallet.getBalance() != 3200.0) {
            throw std::runtime_error("Wallet invariant was not preserved.");
        }

        std::cout << "All Day 108 demonstrations passed.\n";
    } catch (const std::exception& error) {
        std::cerr << "Error: " << error.what() << "\n";
        return 1;
    }
    return 0;
}
