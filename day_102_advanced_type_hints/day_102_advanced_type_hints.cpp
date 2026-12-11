#include <algorithm>
#include <array>
#include <cctype>
#include <cstdint>
#include <functional>
#include <iostream>
#include <map>
#include <memory>
#include <optional>
#include <set>
#include <stdexcept>
#include <string>
#include <type_traits>
#include <unordered_map>
#include <utility>
#include <variant>
#include <vector>

/*
 * Advanced Type Hints: C++17 Type-Safe Contract Engine
 *
 * Demonstrates:
 * - Templates and generic functions
 * - Type traits and compile-time constraints
 * - std::variant and std::optional
 * - std::tuple and structured bindings
 * - Strongly typed identifiers
 * - Enum classes
 * - Type erasure through interfaces
 * - Generic repositories
 * - Policy-based evaluation
 * - Immutable value-oriented domain modeling
 * - Runtime validation
 *
 * Compile:
 * g++ -std=c++17 -Wall -Wextra -Wpedantic -O2 advanced_types.cpp -o advanced_types
 *
 * Run:
 * ./advanced_types
 */

// ---------------------------------------------------------------------
// 1. Strongly typed identifiers
// ---------------------------------------------------------------------

template <typename Tag>
class Identifier {
private:
    std::uint64_t value_;

public:
    explicit Identifier(std::uint64_t value) : value_(value) {
        if (value == 0) {
            throw std::invalid_argument("Identifier cannot be zero");
        }
    }

    std::uint64_t value() const noexcept {
        return value_;
    }

    bool operator==(const Identifier& other) const noexcept {
        return value_ == other.value_;
    }

    bool operator<(const Identifier& other) const noexcept {
        return value_ < other.value_;
    }
};

struct UserTag {};
struct RepositoryTag {};
struct PullRequestTag {};

using UserId = Identifier<UserTag>;
using RepositoryId = Identifier<RepositoryTag>;
using PullRequestId = Identifier<PullRequestTag>;

// ---------------------------------------------------------------------
// 2. Domain enums
// ---------------------------------------------------------------------

enum class Environment {
    Development,
    Testing,
    Production
};

enum class ReviewState {
    Pending,
    Approved,
    ChangesRequested,
    Dismissed
};

enum class CheckState {
    Pending,
    Success,
    Failure
};

enum class PullRequestState {
    Draft,
    Open,
    Closed,
    Merged
};

enum class MergeStrategy {
    MergeCommit,
    Squash,
    Rebase
};

enum class ResultCode {
    Eligible,
    InsufficientApprovals,
    ChangesRequested,
    FailedChecks,
    PendingChecks,
    UnresolvedDiscussions,
    ProtectedBranchViolation,
    InvalidPullRequest,
    Conflict
};

std::string to_string(ReviewState state) {
    switch (state) {
        case ReviewState::Pending: return "pending";
        case ReviewState::Approved: return "approved";
        case ReviewState::ChangesRequested: return "changes_requested";
        case ReviewState::Dismissed: return "dismissed";
    }

    throw std::logic_error("Unknown review state");
}

std::string to_string(ResultCode code) {
    switch (code) {
        case ResultCode::Eligible: return "eligible";
        case ResultCode::InsufficientApprovals: return "insufficient_approvals";
        case ResultCode::ChangesRequested: return "changes_requested";
        case ResultCode::FailedChecks: return "failed_checks";
        case ResultCode::PendingChecks: return "pending_checks";
        case ResultCode::UnresolvedDiscussions: return "unresolved_discussions";
        case ResultCode::ProtectedBranchViolation: return "protected_branch_violation";
        case ResultCode::InvalidPullRequest: return "invalid_pull_request";
        case ResultCode::Conflict: return "conflict";
    }

    throw std::logic_error("Unknown result code");
}

// ---------------------------------------------------------------------
// 3. Generic Result type
// ---------------------------------------------------------------------

template <typename T, typename E>
class Result {
private:
    std::variant<T, E> data_;

    explicit Result(std::variant<T, E> data)
        : data_(std::move(data)) {}

public:
    static Result success(T value) {
        return Result(std::variant<T, E>(std::in_place_index<0>, std::move(value)));
    }

    static Result failure(E error) {
        return Result(std::variant<T, E>(std::in_place_index<1>, std::move(error)));
    }

    bool has_value() const noexcept {
        return data_.index() == 0;
    }

    const T& value() const {
        if (!has_value()) {
            throw std::logic_error("Result contains an error");
        }

        return std::get<0>(data_);
    }

    const E& error() const {
        if (has_value()) {
            throw std::logic_error("Result contains a value");
        }

        return std::get<1>(data_);
    }
};

// ---------------------------------------------------------------------
// 4. Compile-time type traits
// ---------------------------------------------------------------------

template <typename T, typename = void>
struct has_to_string : std::false_type {};

template <typename T>
struct has_to_string<
    T,
    std::void_t<decltype(std::declval<const T&>().to_string())>
> : std::true_type {};

template <typename T>
constexpr bool is_numeric_v =
    std::is_integral_v<T> || std::is_floating_point_v<T>;

template <typename T>
using EnableIfNumeric = std::enable_if_t<is_numeric_v<T>, T>;

template <typename T>
EnableIfNumeric<T> calculate_average(const std::vector<T>& values) {
    if (values.empty()) {
        throw std::invalid_argument("Cannot average an empty collection");
    }

    long double total = 0;

    for (const T& value : values) {
        total += static_cast<long double>(value);
    }

    return static_cast<T>(total / values.size());
}

// ---------------------------------------------------------------------
// 5. Generic transformation algorithms
// ---------------------------------------------------------------------

template <typename InputIterator, typename Function>
auto transform_values(InputIterator first,
                      InputIterator last,
                      Function function)
    -> std::vector<std::invoke_result_t<Function,
                                        typename std::iterator_traits<InputIterator>::value_type>> {

    using Input = typename std::iterator_traits<InputIterator>::value_type;
    using Output = std::invoke_result_t<Function, Input>;

    std::vector<Output> output;

    for (; first != last; ++first) {
        output.push_back(std::invoke(function, *first));
    }

    return output;
}

template <typename T>
std::vector<T> unique_values(const std::vector<T>& values) {
    std::vector<T> output;

    for (const auto& value : values) {
        if (std::find(output.begin(), output.end(), value) == output.end()) {
            output.push_back(value);
        }
    }

    return output;
}

// ---------------------------------------------------------------------
// 6. Domain structures
// ---------------------------------------------------------------------

struct User {
    UserId id;
    std::string username;
    bool active;
};

struct Branch {
    std::string name;
    std::string head_commit;
    bool protected_branch;
};

struct Commit {
    std::string hash;
    std::string message;
    UserId author;
};

struct Review {
    std::uint64_t id;
    UserId reviewer;
    ReviewState state;
    std::string commit_hash;
    std::string comment;
};

struct StatusCheck {
    std::string name;
    CheckState state;
    std::string commit_hash;
};

struct Discussion {
    std::uint64_t id;
    bool resolved;
};

struct PullRequest {
    PullRequestId id;
    RepositoryId repository;
    std::string source_branch;
    std::string target_branch;
    std::string source_commit;
    std::string target_commit;
    PullRequestState state;
    bool draft;
    bool merge_conflict;
    bool base_synchronized;
    std::vector<Review> reviews;
    std::vector<StatusCheck> checks;
    std::vector<Discussion> discussions;
};

// ---------------------------------------------------------------------
// 7. Generic repository
// ---------------------------------------------------------------------

template <typename Key, typename Value>
class RepositoryStore {
private:
    std::map<Key, Value> records_;

public:
    bool insert(const Key& key, Value value) {
        return records_.emplace(key, std::move(value)).second;
    }

    std::optional<std::reference_wrapper<const Value>>
    find(const Key& key) const {
        auto it = records_.find(key);

        if (it == records_.end()) {
            return std::nullopt;
        }

        return std::cref(it->second);
    }

    bool erase(const Key& key) {
        return records_.erase(key) == 1;
    }

    std::size_t size() const noexcept {
        return records_.size();
    }
};

// ---------------------------------------------------------------------
// 8. Type-erased review policy
// ---------------------------------------------------------------------

class IReviewPolicy {
public:
    virtual ~IReviewPolicy() = default;

    virtual std::size_t required_approvals() const noexcept = 0;
    virtual bool require_latest_commit_approval() const noexcept = 0;
};

class StandardReviewPolicy final : public IReviewPolicy {
private:
    std::size_t approvals_;
    bool latest_commit_;

public:
    StandardReviewPolicy(std::size_t approvals, bool latest_commit)
        : approvals_(approvals), latest_commit_(latest_commit) {

        if (approvals > 20) {
            throw std::invalid_argument("Approval requirement exceeds limit");
        }
    }

    std::size_t required_approvals() const noexcept override {
        return approvals_;
    }

    bool require_latest_commit_approval() const noexcept override {
        return latest_commit_;
    }
};

// ---------------------------------------------------------------------
// 9. Branch protection policy
// ---------------------------------------------------------------------

struct BranchProtection {
    std::string branch_pattern;
    bool require_checks = true;
    bool require_conversations = true;
    bool prevent_direct_push = true;
    bool prevent_force_push = true;
    bool prevent_deletion = true;
    bool require_linear_history = false;
    bool allow_administrator_bypass = false;
    bool allow_merge_commits = true;
    bool allow_squash = true;
    bool allow_rebase = true;

    bool matches(const std::string& branch) const {
        if (branch_pattern == "*") {
            return true;
        }

        return branch == branch_pattern;
    }

    bool permits(MergeStrategy strategy) const noexcept {
        switch (strategy) {
            case MergeStrategy::MergeCommit:
                return allow_merge_commits && !require_linear_history;

            case MergeStrategy::Squash:
                return allow_squash;

            case MergeStrategy::Rebase:
                return allow_rebase;
        }

        return false;
    }
};

// ---------------------------------------------------------------------
// 10. Merge evaluation engine
// ---------------------------------------------------------------------

struct Evaluation {
    bool eligible;
    ResultCode code;
    std::vector<std::string> reasons;
};

class GovernanceEngine {
private:
    const IReviewPolicy& review_policy_;
    const BranchProtection& protection_;

public:
    GovernanceEngine(
        const IReviewPolicy& review_policy,
        const BranchProtection& protection
    ) : review_policy_(review_policy), protection_(protection) {}

    Evaluation evaluate(
        const PullRequest& pr,
        MergeStrategy strategy
    ) const {

        std::vector<std::string> reasons;

        auto reject = [&reasons](ResultCode code, const std::string& reason) {
            reasons.push_back(reason);
            return Evaluation{false, code, reasons};
        };

        if (pr.state != PullRequestState::Open) {
            return reject(
                ResultCode::InvalidPullRequest,
                "Pull Request is not open"
            );
        }

        if (pr.draft) {
            return reject(
                ResultCode::InvalidPullRequest,
                "Draft Pull Requests cannot be merged"
            );
        }

        if (pr.source_branch.empty() ||
            pr.target_branch.empty() ||
            pr.source_branch == pr.target_branch ||
            pr.source_commit.empty() ||
            pr.target_commit.empty()) {

            return reject(
                ResultCode::InvalidPullRequest,
                "Invalid branch or commit information"
            );
        }

        if (pr.merge_conflict) {
            return reject(ResultCode::Conflict, "Merge conflicts exist");
        }

        if (!pr.base_synchronized) {
            return reject(
                ResultCode::Conflict,
                "Source branch must synchronize with target branch"
            );
        }

        if (!protection_.matches(pr.target_branch)) {
            return reject(
                ResultCode::ProtectedBranchViolation,
                "Target branch does not match configured protection"
            );
        }

        if (!protection_.permits(strategy)) {
            return reject(
                ResultCode::ProtectedBranchViolation,
                "Selected merge strategy is not permitted"
            );
        }

        std::set<std::uint64_t> approved_reviewers;
        bool changes_requested = false;
        bool latest_commit_approved = false;

        for (const auto& review : pr.reviews) {
            if (review.state == ReviewState::ChangesRequested) {
                changes_requested = true;
            }

            if (review.state == ReviewState::Approved) {
                approved_reviewers.insert(review.reviewer.value());

                if (review.commit_hash == pr.source_commit) {
                    latest_commit_approved = true;
                }
            }
        }

        if (changes_requested) {
            return reject(
                ResultCode::ChangesRequested,
                "An active review requests changes"
            );
        }

        if (approved_reviewers.size() < review_policy_.required_approvals()) {
            return reject(
                ResultCode::InsufficientApprovals,
                "Required distinct approvals are missing"
            );
        }

        if (review_policy_.require_latest_commit_approval() &&
            !latest_commit_approved) {

            return reject(
                ResultCode::InsufficientApprovals,
                "Latest source commit lacks approval"
            );
        }

        if (protection_.require_checks) {
            if (pr.checks.empty()) {
                return reject(
                    ResultCode::PendingChecks,
                    "Required status checks are absent"
                );
            }

            for (const auto& check : pr.checks) {
                if (check.commit_hash != pr.source_commit) {
                    return reject(
                        ResultCode::PendingChecks,
                        "Status check belongs to an outdated commit"
                    );
                }

                if (check.state == CheckState::Failure) {
                    return reject(
                        ResultCode::FailedChecks,
                        "A required status check failed"
                    );
                }

                if (check.state == CheckState::Pending) {
                    return reject(
                        ResultCode::PendingChecks,
                        "A required status check is pending"
                    );
                }
            }
        }

        if (protection_.require_conversations) {
            for (const auto& discussion : pr.discussions) {
                if (!discussion.resolved) {
                    return reject(
                        ResultCode::UnresolvedDiscussions,
                        "Unresolved review discussions exist"
                    );
                }
            }
        }

        return Evaluation{
            true,
            ResultCode::Eligible,
            {"All merge conditions satisfied"}
        };
    }
};

// ---------------------------------------------------------------------
// 11. Strongly typed configuration
// ---------------------------------------------------------------------

template <typename T>
struct ConfigurationValue {
    T value;
    std::string description;

    explicit ConfigurationValue(T initial, std::string detail)
        : value(std::move(initial)),
          description(std::move(detail)) {}
};

template <typename T>
T require_value(const std::optional<T>& value, const std::string& field) {
    if (!value.has_value()) {
        throw std::invalid_argument("Missing configuration: " + field);
    }

    return *value;
}

// ---------------------------------------------------------------------
// 12. Demonstration
// ---------------------------------------------------------------------

int main() {
    try {
        std::cout << "\nADVANCED TYPE HINTS: C++17 GOVERNANCE ENGINE\n";

        UserId owner_id(101);
        RepositoryId repository_id(501);
        PullRequestId pr_id(9001);

        User owner{owner_id, "repository_owner", true};

        Branch source{
            "feature/secure-auth",
            std::string(40, 'a'),
            false
        };

        Branch target{
            "main",
            std::string(40, 'b'),
            true
        };

        std::cout << "\n1. Strongly typed identifiers\n";
        std::cout << "Owner ID: " << owner.id.value() << '\n';

        std::cout << "\n2. Generic algorithms\n";

        std::vector<int> values{10, 20, 30, 20};

        std::cout << "Average: "
                  << calculate_average(values) << '\n';

        auto doubled = transform_values(
            values.begin(),
            values.end(),
            [](int value) { return value * 2; }
        );

        auto unique = unique_values(values);

        std::cout << "Transformed count: " << doubled.size() << '\n';
        std::cout << "Unique count: " << unique.size() << '\n';

        static_assert(is_numeric_v<int>);
        static_assert(is_numeric_v<double>);
        static_assert(!is_numeric_v<std::string>);

        std::cout << "\n3. Generic repository\n";

        RepositoryStore<UserId, User> user_store;

        if (!user_store.insert(owner_id, owner)) {
            throw std::runtime_error("Duplicate user identifier");
        }

        auto stored_user = user_store.find(owner_id);

        if (!stored_user) {
            throw std::runtime_error("User not found");
        }

        std::cout << stored_user->get().username << '\n';

        std::cout << "\n4. Type-erased policy\n";

        StandardReviewPolicy review_policy(2, true);

        BranchProtection protection;
        protection.branch_pattern = "main";
        protection.require_linear_history = true;
        protection.allow_merge_commits = false;

        GovernanceEngine engine(review_policy, protection);

        const std::string latest_hash(40, 'c');

        PullRequest pr{
            pr_id,
            repository_id,
            source.name,
            target.name,
            latest_hash,
            target.head_commit,
            PullRequestState::Open,
            false,
            false,
            true,
            {
                {
                    1,
                    UserId(102),
                    ReviewState::Approved,
                    latest_hash,
                    "Security review completed"
                },
                {
                    2,
                    UserId(103),
                    ReviewState::Approved,
                    latest_hash,
                    "Architecture review completed"
                }
            },
            {
                {"unit-tests", CheckState::Success, latest_hash},
                {"security-scan", CheckState::Success, latest_hash},
                {"build", CheckState::Success, latest_hash}
            },
            {
                {1, true},
                {2, true}
            }
        };

        std::cout << "\n5. Merge eligibility evaluation\n";

        Evaluation decision = engine.evaluate(
            pr,
            MergeStrategy::Squash
        );

        std::cout << "Eligible: "
                  << std::boolalpha
                  << decision.eligible << '\n';

        std::cout << "Result: "
                  << to_string(decision.code) << '\n';

        for (const auto& reason : decision.reasons) {
            std::cout << "- " << reason << '\n';
        }

        if (!decision.eligible) {
            throw std::runtime_error("Expected Pull Request to be eligible");
        }

        std::cout << "\n6. Failure scenario\n";

        PullRequest blocked = pr;
        blocked.checks[1].state = CheckState::Failure;

        Evaluation failed = engine.evaluate(
            blocked,
            MergeStrategy::Squash
        );

        assert(!failed.eligible);
        assert(failed.code == ResultCode::FailedChecks);

        std::cout << "Blocked: " << to_string(failed.code) << '\n';

        std::cout << "\n7. Outdated approval scenario\n";

        PullRequest outdated = pr;
        outdated.reviews[0].commit_hash = std::string(40, 'd');
        outdated.reviews[1].commit_hash = std::string(40, 'd');

        Evaluation stale = engine.evaluate(
            outdated,
            MergeStrategy::Squash
        );

        assert(!stale.eligible);
        assert(stale.code == ResultCode::InsufficientApprovals);

        std::cout << "Blocked: " << to_string(stale.code) << '\n';

        std::cout << "\n8. Strategy enforcement\n";

        Evaluation invalid_strategy = engine.evaluate(
            pr,
            MergeStrategy::MergeCommit
        );

        assert(!invalid_strategy.eligible);

        std::cout << "Blocked: "
                  << to_string(invalid_strategy.code) << '\n';

        std::cout << "\n9. Optional configuration\n";

        std::optional<std::size_t> configured_limit = 100;

        ConfigurationValue<std::size_t> limit(
            require_value(configured_limit, "page_limit"),
            "Maximum result page size"
        );

        assert(limit.value == 100);
        std::cout << limit.description << ": "
                  << limit.value << '\n';

        std::cout << "\nAll C++17 assertions passed.\n";

        return 0;
    }
    catch (const std::exception& error) {
        std::cerr << "Execution error: "
                  << error.what() << '\n';

        return 1;
    }
}
