// Day 111: Testing patterns equivalent to pytest.
// Compile: g++ -std=c++17 -Wall -Wextra -pedantic file.cpp -o day111
//
// C++ does not run pytest. This example demonstrates parameterised test data,
// injected dependencies (a fake function), and temporary test fixtures.

#include <functional>
#include <iostream>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

std::string normaliseUsername(const std::string& value) {
    std::size_t first = value.find_first_not_of(" \t\n\r");
    if (first == std::string::npos) {
        throw std::invalid_argument("username cannot be empty");
    }
    std::size_t last = value.find_last_not_of(" \t\n\r");
    std::string cleaned = value.substr(first, last - first + 1);
    for (char& character : cleaned) {
        if (character >= 'A' && character <= 'Z') {
            character = static_cast<char>(character - 'A' + 'a');
        }
        if (character == ' ' || character == '\t' || character == '\n') {
            throw std::invalid_argument("username contains whitespace");
        }
    }
    return cleaned;
}

using Fetcher = std::function<std::string(const std::string&)>;

std::string fetchDisplayName(const Fetcher& fetcher, int userId) {
    if (userId <= 0) throw std::invalid_argument("user id must be positive");
    std::string name = fetcher("/users/" + std::to_string(userId));
    if (name.empty()) throw std::runtime_error("display name is missing");
    return name;
}

void require(bool condition, const std::string& message) {
    if (!condition) throw std::runtime_error(message);
}

int main() {
    int passed = 0, failed = 0;
    auto run = [&](const std::string& name, const std::function<void()>& test) {
        try { test(); ++passed; std::cout << "PASS: " << name << '\n'; }
        catch (const std::exception& error) {
            ++failed; std::cerr << "FAIL: " << name << " - " << error.what() << '\n';
        }
    };

    run("parameterised username examples", [] {
        const std::vector<std::pair<std::string, std::string>> cases{
            {"Asha", "asha"}, {"  RAVI  ", "ravi"}, {"Mira_21", "mira_21"}
        };
        for (const auto& entry : cases) {
            require(normaliseUsername(entry.first) == entry.second, "wrong normalisation");
        }
    });

    run("invalid username", [] {
        try { (void)normaliseUsername("two words"); }
        catch (const std::invalid_argument&) { return; }
        throw std::runtime_error("expected invalid_argument");
    });

    run("fake dependency", [] {
        std::vector<std::string> calls;
        Fetcher fake = [&](const std::string& endpoint) {
            calls.push_back(endpoint);
            return std::string("Asha Pandey");
        };
        require(fetchDisplayName(fake, 7) == "Asha Pandey", "wrong name");
        require(calls == std::vector<std::string>{"/users/7"}, "wrong call history");
    });

    std::cout << "\nSummary: " << passed << " passed, " << failed << " failed\n";
    return failed == 0 ? 0 : 1;
}
