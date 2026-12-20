// Day 113: Clean C++17 code through small functions and clear ownership.
// Compile: g++ -std=c++17 -Wall -Wextra -pedantic file.cpp -o day113
//
// The domain structure is immutable from the reporting functions' perspective.
// Validation is separated from aggregation and presentation.

#include <climits>
#include <iomanip>
#include <utility>
#include <iostream>
#include <map>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

struct Expense {
    std::string description;
    std::string category;
    long long amountCents;
};

Expense makeExpense(std::string description, std::string category,
                    long long amountCents) {
    if (description.empty()) throw std::invalid_argument("description is required");
    if (category.empty()) throw std::invalid_argument("category is required");
    if (amountCents <= 0) throw std::invalid_argument("amount must be positive");
    return {std::move(description), std::move(category), amountCents};
}

long long totalExpenses(const std::vector<Expense>& expenses) {
    long long total = 0;
    for (const auto& expense : expenses) {
        if (expense.amountCents > 0 &&
            total > (LLONG_MAX - expense.amountCents)) {
            throw std::overflow_error("expense total overflow");
        }
        total += expense.amountCents;
    }
    return total;
}

std::map<std::string, long long> totalsByCategory(
    const std::vector<Expense>& expenses
) {
    std::map<std::string, long long> totals;
    for (const auto& expense : expenses) totals[expense.category] += expense.amountCents;
    return totals;
}

std::string formatMoney(long long cents) {
    std::ostringstream output;
    output << (cents / 100) << '.' << std::setw(2) << std::setfill('0')
           << (cents % 100);
    return output.str();
}

int main() {
    try {
        const std::vector<Expense> expenses{
            makeExpense("Train ticket", "travel", 45000),
            makeExpense("Notebook", "office", 8550),
            makeExpense("Taxi", "travel", 22000)
        };

        std::cout << "EXPENSE SUMMARY\n";
        std::cout << "Overall total: " << formatMoney(totalExpenses(expenses)) << "\n";
        for (const auto& entry : totalsByCategory(expenses)) {
            std::cout << entry.first << ": " << formatMoney(entry.second) << "\n";
        }

        if (totalExpenses(expenses) != 75550) {
            throw std::runtime_error("unexpected total");
        }

        try {
            (void)makeExpense("Invalid", "office", -200);
        } catch (const std::invalid_argument& error) {
            std::cout << "Invalid record rejected: " << error.what() << "\n";
        }

        std::cout << "All Day 113 checks passed.\n";
    } catch (const std::exception& error) {
        std::cerr << "Error: " << error.what() << "\n";
        return 1;
    }
    return 0;
}
