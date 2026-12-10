#include <algorithm>
#include <cstdint>
#include <exception>
#include <functional>
#include <iostream>
#include <map>
#include <memory>
#include <optional>
#include <set>
#include <stdexcept>
#include <string>
#include <type_traits>
#include <typeindex>
#include <unordered_map>
#include <utility>
#include <variant>
#include <vector>

/*
 * TYPE HINTS IN PYTHON
 *
 * C++17 complementary implementation.
 *
 * Demonstrates:
 * - Compile-time type safety
 * - Strong domain types
 * - Templates and generic programming
 * - std::optional
 * - std::variant
 * - std::function
 * - std::type_index
 * - Concepts represented through type traits
 * - Const correctness
 * - Immutable interfaces
 * - Runtime validation
 * - Typed repository storage
 * - Exception safety
 *
 * Compile:
 * g++ -std=c++17 -Wall -Wextra -Wpedantic -O2 type_hints.cpp -o type_hints
 */

namespace typing_demo {

// ---------------------------------------------------------
// 1. Strongly typed identifiers
// ---------------------------------------------------------

struct RepositoryId {
    std::uint64_t value;

    explicit RepositoryId(std::uint64_t id) : value(id) {
        if (id == 0) {
            throw std::invalid_argument(
                "Repository ID must be positive."
            );
        }
    }

    bool operator==(const RepositoryId& other) const {
        return value == other.value;
    }

    bool operator<(const RepositoryId& other) const {
        return value < other.value;
    }
};

struct CommitHash {
    std::string value;

    explicit CommitHash(std::string hash)
        : value(std::move(hash)) {
        if (value.size() < 7 || value.size() > 40) {
            throw std::invalid_argument(
                "Commit hash length must be 7 to 40."
            );
        }

        for (char character : value) {
            const bool hexadecimal =
                (character >= '0' && character <= '9') ||
                (character >= 'a' && character <= 'f');

            if (!hexadecimal) {
                throw std::invalid_argument(
                    "Commit hash must be lowercase hexadecimal."
                );
            }
        }
    }
};

// ---------------------------------------------------------
// 2. Enumerations
// ---------------------------------------------------------

enum class ReviewStatus {
    Pending,
    Approved,
    Rejected
};

enum class RepositoryStatus {
    Active,
    Archived,
    Disabled
};

std::string to_string(ReviewStatus status) {
    switch (status) {
        case ReviewStatus::Pending:
            return "pending";

        case ReviewStatus::Approved:
            return "approved";

        case ReviewStatus::Rejected:
            return "rejected";
    }

    throw std::invalid_argument("Unknown review status.");
}

// ---------------------------------------------------------
// 3. Domain structures
// ---------------------------------------------------------

struct Commit {
    CommitHash hash;
    std::string author;
    std::string message;
    std::size_t files_changed;
    std::size_t additions;
    std::size_t deletions;

    Commit(
        CommitHash commit_hash,
        std::string commit_author,
        std::string commit_message,
        std::size_t files,
        std::size_t added,
        std::size_t removed
    )
        : hash(std::move(commit_hash)),
          author(std::move(commit_author)),
          message(std::move(commit_message)),
          files_changed(files),
          additions(added),
          deletions(removed) {

        if (author.empty() || message.empty()) {
            throw std::invalid_argument(
                "Author and message are required."
            );
        }
    }

    std::size_t total_changes() const {
        return additions + deletions;
    }
};

struct Repository {
    RepositoryId id;
    std::string name;
    std::string language;
    RepositoryStatus status;

    Repository(
        RepositoryId repository_id,
        std::string repository_name,
        std::string repository_language
    )
        : id(repository_id),
          name(std::move(repository_name)),
          language(std::move(repository_language)),
          status(RepositoryStatus::Active) {

        if (name.empty() || language.empty()) {
            throw std::invalid_argument(
                "Repository name and language are required."
            );
        }
    }
};

// ---------------------------------------------------------
// 4. Generic type-safe result
// ---------------------------------------------------------

template <typename T, typename E>
class Result {
private:
    std::variant<T, E> value_;

    explicit Result(std::variant<T, E> value)
        : value_(std::move(value)) {}

public:
    static Result success(T value) {
        return Result(
            std::variant<T, E>(
                std::in_place_index<0>,
                std::move(value)
            )
        );
    }

    static Result failure(E error) {
        return Result(
            std::variant<T, E>(
                std::in_place_index<1>,
                std::move(error)
            )
        );
    }

    bool is_success() const {
        return value_.index() == 0;
    }

    const T& value() const {
        if (!is_success()) {
            throw std::logic_error(
                "Cannot read value from failed result."
            );
        }

        return std::get<0>(value_);
    }

    const E& error() const {
        if (is_success()) {
            throw std::logic_error(
                "Successful result has no error."
            );
        }

        return std::get<1>(value_);
    }
};

// ---------------------------------------------------------
// 5. Generic typed repository cache
// ---------------------------------------------------------

template <typename Key, typename Value>
class TypedCache {
private:
    std::map<Key, Value> values_;

public:
    void insert(const Key& key, Value value) {
        auto result = values_.emplace(key, std::move(value));

        if (!result.second) {
            throw std::invalid_argument("Duplicate cache key.");
        }
    }

    std::optional<std::reference_wrapper<const Value>>
    find(const Key& key) const {
        const auto iterator = values_.find(key);

        if (iterator == values_.end()) {
            return std::nullopt;
        }

        return std::cref(iterator->second);
    }

    bool erase(const Key& key) {
        return values_.erase(key) > 0;
    }

    std::size_t size() const noexcept {
        return values_.size();
    }
};

// ---------------------------------------------------------
// 6. Repository service
// ---------------------------------------------------------

class RepositoryService {
private:
    std::map<RepositoryId, Repository> repositories_;

    std::map<
        RepositoryId,
        std::vector<Commit>
    > commits_;

public:
    void create_repository(Repository repository) {
        const RepositoryId id = repository.id;

        auto inserted = repositories_.emplace(
            id,
            std::move(repository)
        );

        if (!inserted.second) {
            throw std::invalid_argument(
                "Repository already exists."
            );
        }
    }

    void add_commit(
        RepositoryId repository_id,
        Commit commit
    ) {
        auto repository = repositories_.find(repository_id);

        if (repository == repositories_.end()) {
            throw std::out_of_range(
                "Repository does not exist."
            );
        }

        if (
            repository->second.status != RepositoryStatus::Active
        ) {
            throw std::logic_error(
                "Cannot add commits to inactive repository."
            );
        }

        auto& repository_commits = commits_[repository_id];

        const bool duplicate = std::any_of(
            repository_commits.begin(),
            repository_commits.end(),
            [&commit](const Commit& existing) {
                return existing.hash.value == commit.hash.value;
            }
        );

        if (duplicate) {
            throw std::invalid_argument("Duplicate commit hash.");
        }

        repository_commits.push_back(std::move(commit));
    }

    std::optional<std::reference_wrapper<const Repository>>
    find_repository(RepositoryId id) const {
        auto iterator = repositories_.find(id);

        if (iterator == repositories_.end()) {
            return std::nullopt;
        }

        return std::cref(iterator->second);
    }

    std::size_t commit_count(RepositoryId id) const {
        auto iterator = commits_.find(id);

        return iterator == commits_.end()
            ? 0
            : iterator->second.size();
    }

    std::size_t total_changes(RepositoryId id) const {
        auto iterator = commits_.find(id);

        if (iterator == commits_.end()) {
            return 0;
        }

        std::size_t total = 0;

        for (const auto& commit : iterator->second) {
            total += commit.total_changes();
        }

        return total;
    }

    std::vector<Commit> commits_by_author(
        RepositoryId id,
        const std::string& author
    ) const {
        std::vector<Commit> result;

        auto iterator = commits_.find(id);

        if (iterator == commits_.end()) {
            return result;
        }

        std::copy_if(
            iterator->second.begin(),
            iterator->second.end(),
            std::back_inserter(result),
            [&author](const Commit& commit) {
                return commit.author == author;
            }
        );

        return result;
    }
};

// ---------------------------------------------------------
// 7. Generic constrained operations using type traits
// ---------------------------------------------------------

template <
    typename T,
    typename = std::enable_if_t<
        std::is_arithmetic<T>::value
    >
>
T calculate_average(const std::vector<T>& values) {
    if (values.empty()) {
        throw std::invalid_argument(
            "Cannot calculate average of empty collection."
        );
    }

    long double total = 0;

    for (const T& value : values) {
        total += static_cast<long double>(value);
    }

    return static_cast<T>(
        total / static_cast<long double>(values.size())
    );
}

// ---------------------------------------------------------
// 8. Callable contracts
// ---------------------------------------------------------

using IntegerOperation = std::function<int(int, int)>;

int execute_operation(
    const IntegerOperation& operation,
    int first,
    int second
) {
    if (!operation) {
        throw std::invalid_argument(
            "Operation callback cannot be empty."
        );
    }

    return operation(first, second);
}

// ---------------------------------------------------------
// 9. Runtime type inspection
// ---------------------------------------------------------

class RuntimeTypeRegistry {
private:
    std::unordered_map<
        std::string,
        std::type_index
    > types_;

public:
    template <typename T>
    void register_type(const std::string& name) {
        if (name.empty()) {
            throw std::invalid_argument(
                "Type name cannot be empty."
            );
        }

        auto result = types_.emplace(
            name,
            std::type_index(typeid(T))
        );

        if (!result.second) {
            throw std::invalid_argument(
                "Type name already registered."
            );
        }
    }

    bool contains(const std::string& name) const {
        return types_.find(name) != types_.end();
    }

    const std::type_index& get(
        const std::string& name
    ) const {
        auto iterator = types_.find(name);

        if (iterator == types_.end()) {
            throw std::out_of_range(
                "Type is not registered."
            );
        }

        return iterator->second;
    }
};

// ---------------------------------------------------------
// 10. Optional configuration
// ---------------------------------------------------------

struct RepositoryConfiguration {
    std::optional<std::string> description;
    std::optional<std::size_t> maximum_commits;

    std::size_t effective_maximum() const {
        return maximum_commits.value_or(1000);
    }
};

// ---------------------------------------------------------
// 11. Type-safe report
// ---------------------------------------------------------

struct RepositoryReport {
    RepositoryId repository_id;
    std::string repository_name;
    std::size_t commit_count;
    std::size_t total_changes;
};

RepositoryReport generate_report(
    const RepositoryService& service,
    RepositoryId id
) {
    auto repository = service.find_repository(id);

    if (!repository) {
        throw std::out_of_range(
            "Cannot report on missing repository."
        );
    }

    return {
        id,
        repository->get().name,
        service.commit_count(id),
        service.total_changes(id)
    };
}

// ---------------------------------------------------------
// 12. Tests
// ---------------------------------------------------------

void run_tests() {
    assert(calculate_average<int>({10, 20, 30}) == 20);

    assert(
        execute_operation(
            [](int a, int b) { return a + b; },
            10,
            20
        ) == 30
    );

    Result<int, std::string> success =
        Result<int, std::string>::success(42);

    assert(success.is_success());
    assert(success.value() == 42);

    Result<int, std::string> failure =
        Result<int, std::string>::failure("Invalid value");

    assert(!failure.is_success());
    assert(failure.error() == "Invalid value");

    TypedCache<int, std::string> cache;

    cache.insert(1, "Python");

    assert(cache.find(1).has_value());
    assert(cache.size() == 1);

    RuntimeTypeRegistry registry;

    registry.register_type<int>("integer");
    registry.register_type<std::string>("string");

    assert(registry.contains("integer"));
    assert(registry.get("integer") == typeid(int));

    RepositoryConfiguration configuration;

    assert(configuration.effective_maximum() == 1000);

    configuration.maximum_commits = 500;

    assert(configuration.effective_maximum() == 500);

    bool invalid_average_rejected = false;

    try {
        calculate_average<int>({});
    } catch (const std::invalid_argument&) {
        invalid_average_rejected = true;
    }

    assert(invalid_average_rejected);
}

// ---------------------------------------------------------
// 13. Main demonstration
// ---------------------------------------------------------

} // namespace typing_demo

int main() {
    using namespace typing_demo;

    try {
        run_tests();

        RepositoryService service;

        Repository repository(
            RepositoryId(1001),
            "python-type-hints",
            "Python"
        );

        service.create_repository(std::move(repository));

        service.add_commit(
            RepositoryId(1001),
            Commit(
                CommitHash("a123456"),
                "Developer A",
                "Introduce type annotations",
                4,
                120,
                10
            )
        );

        service.add_commit(
            RepositoryId(1001),
            Commit(
                CommitHash("b123456"),
                "Developer B",
                "Add generic data structures",
                3,
                80,
                15
            )
        );

        service.add_commit(
            RepositoryId(1001),
            Commit(
                CommitHash("c123456"),
                "Developer A",
                "Add typed validation",
                2,
                50,
                5
            )
        );

        const RepositoryReport report =
            generate_report(service, RepositoryId(1001));

        std::cout << "TYPE-SAFE REPOSITORY ENGINE\n";
        std::cout << "===========================\n";

        std::cout << "Repository: "
                  << report.repository_name << '\n';

        std::cout << "ID: "
                  << report.repository_id.value << '\n';

        std::cout << "Commits: "
                  << report.commit_count << '\n';

        std::cout << "Total changes: "
                  << report.total_changes << '\n';

        std::cout << "Developer A commits: "
                  << service.commits_by_author(
                         RepositoryId(1001),
                         "Developer A"
                     ).size()
                  << '\n';

        std::cout << "All tests passed.\n";

        return 0;

    } catch (const std::exception& error) {
        std::cerr << "ERROR: " << error.what() << '\n';
        return 1;
    }
}
