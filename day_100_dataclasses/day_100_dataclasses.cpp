#include <algorithm>
#include <chrono>
#include <cctype>
#include <exception>
#include <functional>
#include <iomanip>
#include <iostream>
#include <map>
#include <optional>
#include <set>
#include <sstream>
#include <stdexcept>
#include <string>
#include <unordered_map>
#include <unordered_set>
#include <utility>
#include <vector>

/*
 * C++17 Dataclass-inspired repository governance engine.
 *
 * C++ does not provide native Python dataclasses.
 * Structs, constructors, validation, and aggregate initialization
 * provide explicit data-oriented domain modeling.
 *
 * Implements:
 * - Repository and branch state
 * - Commits and changesets
 * - Pull Request lifecycle
 * - Review decisions and comments
 * - Approval policy
 * - Status checks
 * - Protected branches
 * - Merge strategies
 * - Eligibility evaluation
 * - Audit records
 */

using namespace std;

class DomainError : public runtime_error {
public:
    using runtime_error::runtime_error;
};

class ValidationError : public DomainError {
public:
    using DomainError::DomainError;
};

class WorkflowError : public DomainError {
public:
    using DomainError::DomainError;
};

class AuthorizationError : public DomainError {
public:
    using DomainError::DomainError;
};

enum class Role {
    Contributor,
    Developer,
    Maintainer,
    Administrator
};

enum class PRState {
    Draft,
    Open,
    Closed,
    Merged
};

enum class ReviewState {
    Commented,
    Approved,
    ChangesRequested,
    Dismissed
};

enum class CheckState {
    Pending,
    Success,
    Failure
};

enum class MergeStrategy {
    MergeCommit,
    Squash,
    Rebase
};

string toString(PRState state) {
    switch (state) {
        case PRState::Draft: return "DRAFT";
        case PRState::Open: return "OPEN";
        case PRState::Closed: return "CLOSED";
        case PRState::Merged: return "MERGED";
    }
    throw DomainError("Unknown PR state.");
}

string toString(Role role) {
    switch (role) {
        case Role::Contributor: return "CONTRIBUTOR";
        case Role::Developer: return "DEVELOPER";
        case Role::Maintainer: return "MAINTAINER";
        case Role::Administrator: return "ADMIN";
    }
    throw DomainError("Unknown role.");
}

string toString(MergeStrategy strategy) {
    switch (strategy) {
        case MergeStrategy::MergeCommit: return "MERGE";
        case MergeStrategy::Squash: return "SQUASH";
        case MergeStrategy::Rebase: return "REBASE";
    }
    throw DomainError("Unknown strategy.");
}

void requireNonEmpty(const string& value, const string& field) {
    if (value.empty() ||
        all_of(value.begin(), value.end(), [](unsigned char c) {
            return isspace(c);
        })) {
        throw ValidationError(field + " cannot be empty.");
    }
}

bool eligibleReviewer(Role role) {
    return role == Role::Developer ||
           role == Role::Maintainer ||
           role == Role::Administrator;
}

struct User {
    string id;
    string username;
    Role role;
    bool active = true;

    User(string idValue, string usernameValue, Role roleValue,
         bool activeValue = true)
        : id(move(idValue)),
          username(move(usernameValue)),
          role(roleValue),
          active(activeValue) {
        requireNonEmpty(id, "User ID");
        requireNonEmpty(username, "Username");
    }
};

struct Commit {
    string id;
    string authorId;
    string message;
    vector<string> files;
    vector<string> parents;

    Commit(string idValue, string authorValue, string messageValue,
           vector<string> filesValue,
           vector<string> parentsValue = {})
        : id(move(idValue)),
          authorId(move(authorValue)),
          message(move(messageValue)),
          files(move(filesValue)),
          parents(move(parentsValue)) {
        requireNonEmpty(id, "Commit ID");
        requireNonEmpty(authorId, "Commit author");
        requireNonEmpty(message, "Commit message");

        unordered_set<string> uniqueFiles;
        for (const auto& file : files) {
            requireNonEmpty(file, "File path");
            if (!uniqueFiles.insert(file).second) {
                throw ValidationError("Duplicate file path.");
            }
        }
    }
};

struct Branch {
    string name;
    vector<Commit> commits;
    bool protectedBranch = false;
    bool deleted = false;
    unsigned long long version = 0;

    explicit Branch(string branchName) : name(move(branchName)) {
        requireNonEmpty(name, "Branch name");
    }

    optional<string> headId() const {
        if (commits.empty()) {
            return nullopt;
        }
        return commits.back().id;
    }

    void append(const Commit& commit, const User& actor) {
        if (deleted) {
            throw WorkflowError("Branch is deleted.");
        }

        if (protectedBranch &&
            actor.role != Role::Maintainer &&
            actor.role != Role::Administrator) {
            throw AuthorizationError("Direct push denied.");
        }

        auto duplicate = find_if(
            commits.begin(), commits.end(),
            [&](const Commit& item) {
                return item.id == commit.id;
            }
        );

        if (duplicate != commits.end()) {
            throw ValidationError("Duplicate commit.");
        }

        commits.push_back(commit);
        ++version;
    }
};

struct Review {
    string id;
    string reviewerId;
    ReviewState state;
    string commitId;
    chrono::system_clock::time_point submittedAt =
        chrono::system_clock::now();
};

struct ReviewComment {
    string id;
    string reviewerId;
    string file;
    unsigned int line;
    string body;
    bool resolved = false;
};

struct Discussion {
    string id;
    vector<ReviewComment> comments;
    bool resolved = false;
};

struct StatusCheck {
    string name;
    string commitId;
    CheckState state;
    string details;
};

struct ApprovalPolicy {
    size_t requiredApprovals = 1;
    bool dismissStale = true;
    bool rejectAuthorApproval = true;
};

struct BranchProtection {
    string branchName;
    set<string> requiredChecks;
    ApprovalPolicy approvalPolicy;
    bool requirePullRequest = true;
    bool requireResolvedConversations = true;
    bool requireLinearHistory = false;
    bool allowDirectPush = false;
    bool allowForcePush = false;
    bool allowDeletion = false;
    bool enforceAdmins = true;
    bool allowAdminBypass = false;
};

struct PullRequest {
    unsigned int number;
    string title;
    string authorId;
    string sourceBranch;
    string targetBranch;
    optional<string> baseHead;
    PRState state;
    set<string> changedFiles;
    vector<Review> reviews;
    vector<ReviewComment> comments;
    vector<Discussion> discussions;
    map<string, StatusCheck> checks;
    optional<string> mergeCommit;

    PullRequest(unsigned int numberValue, string titleValue,
                string authorValue, string sourceValue,
                string targetValue, optional<string> baseValue,
                bool draft)
        : number(numberValue),
          title(move(titleValue)),
          authorId(move(authorValue)),
          sourceBranch(move(sourceValue)),
          targetBranch(move(targetValue)),
          baseHead(move(baseValue)),
          state(draft ? PRState::Draft : PRState::Open) {
        if (number == 0) {
            throw ValidationError("Invalid PR number.");
        }

        requireNonEmpty(title, "PR title");
        requireNonEmpty(authorId, "PR author");

        if (sourceBranch == targetBranch) {
            throw ValidationError("Source and target must differ.");
        }
    }

    void submitForReview() {
        if (state != PRState::Draft) {
            throw WorkflowError("PR is not a draft.");
        }
        state = PRState::Open;
    }

    void close() {
        if (state != PRState::Open) {
            throw WorkflowError("Only open PRs can close.");
        }
        state = PRState::Closed;
    }

    void reopen(optional<string> newBase) {
        if (state != PRState::Closed) {
            throw WorkflowError("Only closed PRs can reopen.");
        }
        baseHead = move(newBase);
        state = PRState::Open;
    }

    void addChanges(const Commit& commit) {
        if (state != PRState::Open && state != PRState::Draft) {
            throw WorkflowError("PR cannot be modified.");
        }
        changedFiles.insert(commit.files.begin(), commit.files.end());
    }
};

struct AuditEvent {
    string actorId;
    string action;
    string entity;
    chrono::system_clock::time_point timestamp =
        chrono::system_clock::now();
};

struct Eligibility {
    bool allowed;
    vector<string> reasons;
    size_t approvalCount;
};

class Repository {
private:
    string name;
    unordered_map<string, User> users;
    unordered_map<string, Branch> branches;
    unordered_map<unsigned int, PullRequest> pullRequests;
    unordered_map<string, BranchProtection> protections;
    vector<AuditEvent> audit;
    unsigned int nextPR = 1;

    void record(const User& actor, string action, string entity) {
        audit.push_back({
            actor.id,
            move(action),
            move(entity),
            chrono::system_clock::now()
        });
    }

public:
    explicit Repository(string repositoryName)
        : name(move(repositoryName)) {
        requireNonEmpty(name, "Repository name");
    }

    void addUser(const User& user) {
        if (!users.emplace(user.id, user).second) {
            throw ValidationError("Duplicate user.");
        }
    }

    const User& getUser(const string& id) const {
        auto it = users.find(id);
        if (it == users.end()) {
            throw AuthorizationError("Unknown user.");
        }
        return it->second;
    }

    void addBranch(Branch branch) {
        string branchName = branch.name;
        if (!branches.emplace(branchName, move(branch)).second) {
            throw ValidationError("Duplicate branch.");
        }
    }

    Branch& getBranch(const string& nameValue) {
        auto it = branches.find(nameValue);
        if (it == branches.end()) {
            throw ValidationError("Branch not found.");
        }
        return it->second;
    }

    const Branch& getBranch(const string& nameValue) const {
        auto it = branches.find(nameValue);
        if (it == branches.end()) {
            throw ValidationError("Branch not found.");
        }
        return it->second;
    }

    void protectBranch(BranchProtection protection) {
        Branch& branch = getBranch(protection.branchName);
        branch.protectedBranch = true;
        protections[protection.branchName] = move(protection);
    }

    PullRequest& createPR(const string& actorId,
                          const string& title,
                          const string& sourceName,
                          const string& targetName,
                          bool draft = false) {
        const User& actor = getUser(actorId);

        if (!actor.active) {
            throw AuthorizationError("Inactive contributor.");
        }

        Branch& source = getBranch(sourceName);
        Branch& target = getBranch(targetName);

        if (source.deleted || target.deleted) {
            throw WorkflowError("Branch is deleted.");
        }

        if (source.commits.empty()) {
            throw WorkflowError("Source branch is empty.");
        }

        PullRequest pr(
            nextPR,
            title,
            actor.id,
            sourceName,
            targetName,
            target.headId(),
            draft
        );

        for (const Commit& commit : source.commits) {
            pr.addChanges(commit);
        }

        unsigned int number = nextPR++;
        auto result = pullRequests.emplace(number, move(pr));

        record(actor, "PR_CREATED", to_string(number));
        return result.first->second;
    }

    PullRequest& getPR(unsigned int number) {
        auto it = pullRequests.find(number);
        if (it == pullRequests.end()) {
            throw ValidationError("PR not found.");
        }
        return it->second;
    }

    void submitReview(unsigned int number,
                      const string& reviewerId,
                      ReviewState state) {
        PullRequest& pr = getPR(number);
        const User& reviewer = getUser(reviewerId);

        if (pr.state != PRState::Open) {
            throw WorkflowError("PR is not open.");
        }

        if (!reviewer.active || !eligibleReviewer(reviewer.role)) {
            throw AuthorizationError("Reviewer is ineligible.");
        }

        if (reviewer.id == pr.authorId) {
            throw AuthorizationError("Self-review prohibited.");
        }

        const Branch& source = getBranch(pr.sourceBranch);
        if (!source.headId()) {
            throw WorkflowError("Source branch has no head.");
        }

        pr.reviews.push_back({
            "review-" + to_string(pr.reviews.size() + 1),
            reviewer.id,
            state,
            *source.headId(),
            chrono::system_clock::now()
        });

        record(reviewer, "REVIEW_SUBMITTED", to_string(number));
    }

    void setCheck(unsigned int number, StatusCheck check) {
        PullRequest& pr = getPR(number);

        if (pr.state != PRState::Open) {
            throw WorkflowError("PR is not open.");
        }

        requireNonEmpty(check.name, "Check name");
        pr.checks[check.name] = move(check);
    }

    Eligibility evaluate(unsigned int number,
                         MergeStrategy strategy,
                         const string& actorId) const {
        auto prIt = pullRequests.find(number);
        if (prIt == pullRequests.end()) {
            throw ValidationError("PR not found.");
        }

        const PullRequest& pr = prIt->second;
        const User& actor = getUser(actorId);
        const Branch& source = getBranch(pr.sourceBranch);
        const Branch& target = getBranch(pr.targetBranch);

        vector<string> reasons;

        if (!actor.active) {
            reasons.push_back("Inactive merge actor.");
        }

        if (pr.state != PRState::Open) {
            reasons.push_back("PR is not open.");
        }

        if (source.deleted || target.deleted) {
            reasons.push_back("Branch unavailable.");
        }

        if (target.headId() != pr.baseHead) {
            reasons.push_back("Target branch has advanced.");
        }

        auto protectionIt = protections.find(pr.targetBranch);

        if (protectionIt == protections.end()) {
            return {reasons.empty(), reasons, 0};
        }

        const BranchProtection& protection = protectionIt->second;

        if (actor.role == Role::Administrator &&
            protection.allowAdminBypass) {
            return {reasons.empty(), reasons, 0};
        }

        if (actor.role == Role::Administrator &&
            !protection.enforceAdmins) {
            return {reasons.empty(), reasons, 0};
        }

        if (actor.role != Role::Maintainer &&
            actor.role != Role::Administrator) {
            reasons.push_back("Insufficient merge permission.");
        }

        if (pr.state == PRState::Draft) {
            reasons.push_back("Draft PR cannot merge.");
        }

        if (pr.changedFiles.empty()) {
            reasons.push_back("No proposed changes.");
        }

        if (strategy == MergeStrategy::MergeCommit &&
            protection.requireLinearHistory) {
            reasons.push_back("Linear history required.");
        }

        map<string, Review> latestReviews;

        for (const Review& review : pr.reviews) {
            auto it = latestReviews.find(review.reviewerId);

            if (it == latestReviews.end() ||
                review.submittedAt > it->second.submittedAt) {
                latestReviews[review.reviewerId] = review;
            }
        }

        unordered_set<string> approved;
        bool changesRequested = false;

        for (const auto& pair : latestReviews) {
            const Review& review = pair.second;

            if (review.state == ReviewState::ChangesRequested) {
                changesRequested = true;
            }

            if (review.state != ReviewState::Approved) {
                continue;
            }

            if (protection.approvalPolicy.rejectAuthorApproval &&
                review.reviewerId == pr.authorId) {
                continue;
            }

            if (protection.approvalPolicy.dismissStale &&
                review.commitId != source.headId().value_or("")) {
                continue;
            }

            approved.insert(review.reviewerId);
        }

        if (changesRequested) {
            reasons.push_back("Review changes requested.");
        }

        if (approved.size() <
            protection.approvalPolicy.requiredApprovals) {
            reasons.push_back("Approval requirement not met.");
        }

        for (const string& required : protection.requiredChecks) {
            auto check = pr.checks.find(required);

            if (check == pr.checks.end() ||
                check->second.state != CheckState::Success ||
                check->second.commitId != source.headId().value_or("")) {
                reasons.push_back("Required check missing, failed, or stale: " +
                                  required);
            }
        }

        if (protection.requireResolvedConversations) {
            for (const auto& discussion : pr.discussions) {
                if (!discussion.resolved) {
                    reasons.push_back("Unresolved discussion.");
                    break;
                }
            }

            for (const auto& comment : pr.comments) {
                if (!comment.resolved) {
                    reasons.push_back("Unresolved review comment.");
                    break;
                }
            }
        }

        return {
            reasons.empty(),
            reasons,
            approved.size()
        };
    }

    Commit merge(unsigned int number,
                 const string& actorId,
                 MergeStrategy strategy) {
        Eligibility result = evaluate(number, strategy, actorId);

        if (!result.allowed) {
            string message = "Merge rejected:";
            for (const string& reason : result.reasons) {
                message += " " + reason;
            }
            throw WorkflowError(message);
        }

        PullRequest& pr = getPR(number);
        const User& actor = getUser(actorId);
        Branch& source = getBranch(pr.sourceBranch);
        Branch& target = getBranch(pr.targetBranch);

        // Generate a unique demonstration identifier.
        // Production repositories should use real content-addressed commits.
        string payload = pr.title + ":" +
                         toString(strategy) + ":" +
                         source.headId().value_or("") + ":" +
                         target.headId().value_or("");

        size_t hashValue = hash<string>{}(payload);
        stringstream hashStream;
        hashStream << hex << hashValue;

        string commitId = hashStream.str();
        if (commitId.size() < 7) {
            commitId.insert(0, 7 - commitId.size(), '0');
        }

        vector<string> files(
            pr.changedFiles.begin(),
            pr.changedFiles.end()
        );

        vector<string> parents;
        if (target.headId()) parents.push_back(*target.headId());
        if (source.headId()) parents.push_back(*source.headId());

        Commit merged(
            commitId,
            actor.id,
            toString(strategy) + " PR #" + to_string(number),
            move(files),
            move(parents)
        );

        // Mutation occurs only after all eligibility checks pass.
        target.commits.push_back(merged);
        ++target.version;

        pr.mergeCommit = merged.id;
        pr.state = PRState::Merged;

        record(actor, "PR_MERGED", to_string(number));
        return merged;
    }

    size_t auditCount() const {
        return audit.size();
    }

    size_t pullRequestCount() const {
        return pullRequests.size();
    }
};

int main() {
    try {
        Repository repository("enterprise-platform");

        User alice("u1", "alice", Role::Contributor);
        User bob("u2", "bob", Role::Developer);
        User carol("u3", "carol", Role::Maintainer);

        repository.addUser(alice);
        repository.addUser(bob);
        repository.addUser(carol);

        Branch mainBranch("main");
        Branch featureBranch("feature/dataclass-governance");

        Commit initial(
            "a100001",
            carol.id,
            "Initialize repository",
            {"README.md"}
        );

        Commit implementation(
            "b200001",
            alice.id,
            "Implement governance structures",
            {"models.hpp", "governance.cpp"}
        );

        mainBranch.commits.push_back(initial);
        featureBranch.commits.push_back(initial);
        featureBranch.commits.push_back(implementation);

        repository.addBranch(move(mainBranch));
        repository.addBranch(move(featureBranch));

        BranchProtection policy;
        policy.branchName = "main";
        policy.requiredChecks = {"unit-tests", "security-scan"};
        policy.approvalPolicy.requiredApprovals = 1;
        policy.approvalPolicy.dismissStale = true;
        policy.requireResolvedConversations = true;
        policy.requireLinearHistory = true;

        repository.protectBranch(policy);

        PullRequest& pr = repository.createPR(
            alice.id,
            "Add repository governance engine",
            "feature/dataclass-governance",
            "main"
        );

        repository.submitReview(
            pr.number,
            bob.id,
            ReviewState::Approved
        );

        repository.setCheck(
            pr.number,
            {"unit-tests", "b200001", CheckState::Success, "Passed"}
        );

        repository.setCheck(
            pr.number,
            {"security-scan", "b200001", CheckState::Success, "Passed"}
        );

        cout << "Repository: enterprise-platform\n";
        cout << "Pull Request: #" << pr.number << "\n";
        cout << "State: " << toString(pr.state) << "\n";

        Eligibility eligibility = repository.evaluate(
            pr.number,
            MergeStrategy::Squash,
            carol.id
        );

        cout << "Merge eligible: "
             << boolalpha << eligibility.allowed << "\n";

        for (const string& reason : eligibility.reasons) {
            cout << "Blocked: " << reason << "\n";
        }

        if (!eligibility.allowed) {
            throw WorkflowError("Unexpected merge rejection.");
        }

        Commit merged = repository.merge(
            pr.number,
            carol.id,
            MergeStrategy::Squash
        );

        cout << "Merge commit: " << merged.id << "\n";
        cout << "Final state: " << toString(pr.state) << "\n";
        cout << "Audit events: " << repository.auditCount() << "\n";

        if (pr.state != PRState::Merged) {
            throw WorkflowError("Final PR state is incorrect.");
        }

        cout << "All governance assertions passed.\n";
    }
    catch (const exception& error) {
        cerr << "Execution error: " << error.what() << "\n";
        return 1;
    }

    return 0;
}
