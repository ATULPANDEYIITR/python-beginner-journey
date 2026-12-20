// Day 109: Introduction to software testing.
// Compile: g++ -std=c++17 -Wall -Wextra -pedantic file.cpp -o day109
//
// The tiny test runner below shows assertions, positive tests, negative tests,
// and boundary-value testing without requiring a third-party test framework.

#include <cmath>
#include <functional>
#include <iostream>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

double calculateAverage(const std::vector<double>& values) {
    if (values.empty()) {
        throw std::invalid_argument("values must not be empty");
    }
    double total = 0.0;
    for (double value : values) total += value;
    return total / static_cast<double>(values.size());
}

std::string classifyScore(int score) {
    if (score < 0 || score > 100) {
        throw std::out_of_range("score must be between 0 and 100");
    }
    if (score >= 90) return "excellent";
    if (score >= 60) return "pass";
    return "needs improvement";
}

struct TestCase {
    std::string name;
    std::function<void()> run;
};

int main() {
    std::vector<TestCase> tests;

    tests.push_back({"average happy path", [] {
        // Arrange, Act, Assert.
        const std::vector<double> values{10, 20, 30};
        if (calculateAverage(values) != 20.0) {
            throw std::runtime_error("expected average 20");
        }
    }});

    tests.push_back({"empty average is rejected", [] {
        try {
            (void)calculateAverage({});
        } catch (const std::invalid_argument&) {
            return;
        }
        throw std::runtime_error("expected invalid_argument");
    }});

    tests.push_back({"score boundary values", [] {
        if (classifyScore(59) != "needs improvement" ||
            classifyScore(60) != "pass" ||
            classifyScore(89) != "pass" ||
            classifyScore(90) != "excellent" ||
            classifyScore(100) != "excellent") {
            throw std::runtime_error("boundary classification failed");
        }
    }});

    tests.push_back({"out-of-range score is rejected", [] {
        try {
            (void)classifyScore(101);
        } catch (const std::out_of_range&) {
            return;
        }
        throw std::runtime_error("expected out_of_range");
    }});

    int passed = 0;
    int failed = 0;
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
