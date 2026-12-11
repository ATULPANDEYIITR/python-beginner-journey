import java.time.Instant;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Collections;
import java.util.EnumSet;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.function.Predicate;
import java.util.stream.Collectors;

/**
 * Advanced Type Hints: Java 17 Enterprise Type Contracts
 *
 * Demonstrates:
 * - Generic classes and methods
 * - Bounded type parameters
 * - Wildcards and variance
 * - Generic interfaces
 * - Records and immutable data structures
 * - Enum-based state modeling
 * - Sealed-independent Java 17 domain modeling
 * - Functional interfaces
 * - Optional and defensive validation
 * - Generic service abstractions
 * - Runtime contract validation
 * - Policy objects and state transitions
 * - Concurrent collections
 *
 * Compile:
 * javac AdvancedTypeHints.java
 *
 * Run:
 * java AdvancedTypeHints
 */

public class AdvancedTypeHints {

    // ---------------------------------------------------------------
    // 1. Strongly typed domain identifiers
    // ---------------------------------------------------------------

    record UserId(long value) {
        UserId {
            if (value <= 0) {
                throw new IllegalArgumentException(
                    "User ID must be positive"
                );
            }
        }
    }

    record RepositoryId(long value) {
        RepositoryId {
            if (value <= 0) {
                throw new IllegalArgumentException(
                    "Repository ID must be positive"
                );
            }
        }
    }

    record PullRequestId(long value) {
        PullRequestId {
            if (value <= 0) {
                throw new IllegalArgumentException(
                    "Pull Request ID must be positive"
                );
            }
        }
    }

    // ---------------------------------------------------------------
    // 2. Domain enums
    // ---------------------------------------------------------------

    enum Environment {
        DEVELOPMENT,
        TESTING,
        PRODUCTION
    }

    enum ReviewState {
        PENDING,
        APPROVED,
        CHANGES_REQUESTED,
        DISMISSED
    }

    enum CheckState {
        PENDING,
        SUCCESS,
        FAILURE
    }

    enum PullRequestState {
        DRAFT,
        OPEN,
        CLOSED,
        MERGED
    }

    enum MergeStrategy {
        MERGE_COMMIT,
        SQUASH,
        REBASE
    }

    enum DecisionCode {
        ELIGIBLE,
        INSUFFICIENT_APPROVALS,
        CHANGES_REQUESTED,
        FAILED_CHECKS,
        PENDING_CHECKS,
        UNRESOLVED_DISCUSSIONS,
        STALE_APPROVALS,
        BRANCH_PROTECTION,
        MERGE_CONFLICT,
        INVALID_STATE
    }

    // ---------------------------------------------------------------
    // 3. Immutable records
    // ---------------------------------------------------------------

    record User(
        UserId id,
        String username,
        boolean active,
        Set<String> roles
    ) {
        User {
            Objects.requireNonNull(id);
            Objects.requireNonNull(username);
            Objects.requireNonNull(roles);

            if (username.isBlank() || username.length() > 128) {
                throw new IllegalArgumentException("Invalid username");
            }

            roles = Set.copyOf(roles);
        }

        boolean hasRole(String role) {
            return roles.contains(role);
        }
    }

    record Repository(
        RepositoryId id,
        String name,
        UserId owner,
        Environment environment
    ) {
        Repository {
            Objects.requireNonNull(id);
            Objects.requireNonNull(owner);
            Objects.requireNonNull(environment);

            if (name == null || name.isBlank() || name.length() > 128) {
                throw new IllegalArgumentException(
                    "Invalid repository name"
                );
            }
        }
    }

    record Commit(
        String hash,
        String message,
        UserId author,
        Instant createdAt
    ) {
        Commit {
            Objects.requireNonNull(hash);
            Objects.requireNonNull(message);
            Objects.requireNonNull(author);
            Objects.requireNonNull(createdAt);

            if (!hash.matches("[a-fA-F0-9]{40}")) {
                throw new IllegalArgumentException("Invalid commit hash");
            }

            if (message.isBlank()) {
                throw new IllegalArgumentException("Commit message is empty");
            }
        }
    }

    record Review(
        long id,
        UserId reviewerId,
        ReviewState state,
        String commitHash,
        String comment,
        Instant submittedAt
    ) {
        Review {
            if (id <= 0) {
                throw new IllegalArgumentException("Invalid review ID");
            }

            Objects.requireNonNull(reviewerId);
            Objects.requireNonNull(state);
            Objects.requireNonNull(commitHash);
            Objects.requireNonNull(comment);
            Objects.requireNonNull(submittedAt);

            if (!commitHash.matches("[a-fA-F0-9]{40}")) {
                throw new IllegalArgumentException("Invalid commit hash");
            }

            if (comment.length() > 4000) {
                throw new IllegalArgumentException("Comment too long");
            }
        }
    }

    record StatusCheck(
        String name,
        CheckState state,
        String commitHash
    ) {
        StatusCheck {
            if (name == null || name.isBlank()) {
                throw new IllegalArgumentException("Invalid check name");
            }

            Objects.requireNonNull(state);
            Objects.requireNonNull(commitHash);
        }
    }

    record Discussion(
        long id,
        boolean resolved
    ) {
        Discussion {
            if (id <= 0) {
                throw new IllegalArgumentException(
                    "Discussion ID must be positive"
                );
            }
        }
    }

    record Branch(
        String name,
        String headCommit,
        boolean protectedBranch
    ) {
        Branch {
            if (name == null || name.isBlank()) {
                throw new IllegalArgumentException("Invalid branch name");
            }

            Objects.requireNonNull(headCommit);
        }
    }

    record PullRequest(
        PullRequestId id,
        RepositoryId repositoryId,
        String sourceBranch,
        String targetBranch,
        String sourceCommit,
        String targetCommit,
        PullRequestState state,
        boolean draft,
        boolean mergeConflict,
        boolean baseSynchronized,
        List<Review> reviews,
        List<StatusCheck> checks,
        List<Discussion> discussions
    ) {
        PullRequest {
            Objects.requireNonNull(id);
            Objects.requireNonNull(repositoryId);
            Objects.requireNonNull(sourceBranch);
            Objects.requireNonNull(targetBranch);
            Objects.requireNonNull(sourceCommit);
            Objects.requireNonNull(targetCommit);
            Objects.requireNonNull(state);

            reviews = List.copyOf(reviews);
            checks = List.copyOf(checks);
            discussions = List.copyOf(discussions);
        }
    }

    // ---------------------------------------------------------------
    // 4. Generic repository interface
    // ---------------------------------------------------------------

    interface RepositoryStore<K, V> {
        V save(K key, V value);

        Optional<V> find(K key);

        boolean delete(K key);

        Collection<V> findAll();
    }

    static class ConcurrentRepository<K, V>
        implements RepositoryStore<K, V> {

        private final Map<K, V> records = new ConcurrentHashMap<>();

        @Override
        public V save(K key, V value) {
            Objects.requireNonNull(key);
            Objects.requireNonNull(value);

            return records.compute(key, (existingKey, existingValue) -> value);
        }

        @Override
        public Optional<V> find(K key) {
            Objects.requireNonNull(key);
            return Optional.ofNullable(records.get(key));
        }

        @Override
        public boolean delete(K key) {
            Objects.requireNonNull(key);
            return records.remove(key) != null;
        }

        @Override
        public Collection<V> findAll() {
            return List.copyOf(records.values());
        }
    }

    // ---------------------------------------------------------------
    // 5. Bounded generics
    // ---------------------------------------------------------------

    interface Identifiable {
        long identifier();
    }

    record AuditRecord(
        long identifier,
        String action,
        Instant timestamp
    ) implements Identifiable {

        AuditRecord {
            if (identifier <= 0) {
                throw new IllegalArgumentException("Invalid identifier");
            }

            if (action == null || action.isBlank()) {
                throw new IllegalArgumentException("Invalid action");
            }

            Objects.requireNonNull(timestamp);
        }
    }

    static <T extends Identifiable> Optional<T> findByIdentifier(
        Collection<T> records,
        long identifier
    ) {
        return records.stream()
            .filter(record -> record.identifier() == identifier)
            .findFirst();
    }

    // ---------------------------------------------------------------
    // 6. Wildcards and variance
    // ---------------------------------------------------------------

    static double sumNumbers(List<? extends Number> values) {
        return values.stream()
            .mapToDouble(Number::doubleValue)
            .sum();
    }

    static void addDefaultRoles(
        Collection<? super String> destination
    ) {
        destination.add("READER");
        destination.add("REVIEWER");
    }

    static <T> List<T> immutableCopy(
        Collection<? extends T> source
    ) {
        return List.copyOf(source);
    }

    // ---------------------------------------------------------------
    // 7. Generic validation contracts
    // ---------------------------------------------------------------

    @FunctionalInterface
    interface Validator<T> {
        Optional<String> validate(T value);
    }

    static <T> void requireValid(
        T value,
        Validator<T> validator
    ) {
        Objects.requireNonNull(value);

        Optional<String> error = validator.validate(value);

        if (error.isPresent()) {
            throw new IllegalArgumentException(error.get());
        }
    }

    static Validator<User> userValidator() {
        return user -> {
            if (!user.active()) {
                return Optional.of("Inactive reviewer");
            }

            if (user.username().isBlank()) {
                return Optional.of("Empty username");
            }

            return Optional.empty();
        };
    }

    // ---------------------------------------------------------------
    // 8. Review approval policy
    // ---------------------------------------------------------------

    interface ApprovalPolicy {
        int requiredApprovals();

        boolean requireLatestCommitApproval();
    }

    record StandardApprovalPolicy(
        int requiredApprovals,
        boolean requireLatestCommitApproval,
        boolean preventSelfApproval
    ) implements ApprovalPolicy {

        StandardApprovalPolicy {
            if (requiredApprovals < 0 || requiredApprovals > 20) {
                throw new IllegalArgumentException(
                    "Invalid approval count"
                );
            }
        }
    }

    // ---------------------------------------------------------------
    // 9. Branch protection policy
    // ---------------------------------------------------------------

    record BranchProtectionPolicy(
        String protectedBranch,
        boolean requireChecks,
        boolean requireResolvedDiscussions,
        boolean preventDirectPush,
        boolean preventForcePush,
        boolean preventDeletion,
        boolean requireLinearHistory,
        boolean allowAdministratorBypass,
        Set<MergeStrategy> permittedStrategies
    ) {
        BranchProtectionPolicy {
            Objects.requireNonNull(protectedBranch);

            if (protectedBranch.isBlank()) {
                throw new IllegalArgumentException(
                    "Protected branch cannot be empty"
                );
            }

            permittedStrategies = Set.copyOf(permittedStrategies);
        }

        boolean protects(String branch) {
            return protectedBranch.equals("*") ||
                   protectedBranch.equals(branch);
        }

        boolean allows(MergeStrategy strategy) {
            return permittedStrategies.contains(strategy);
        }
    }

    // ---------------------------------------------------------------
    // 10. Evaluation result
    // ---------------------------------------------------------------

    record MergeDecision(
        boolean eligible,
        DecisionCode code,
        List<String> reasons,
        int approvalCount
    ) {
        MergeDecision {
            Objects.requireNonNull(code);
            reasons = List.copyOf(reasons);
        }
    }

    // ---------------------------------------------------------------
    // 11. Enterprise merge-eligibility service
    // ---------------------------------------------------------------

    static class MergeEligibilityService {

        private final ApprovalPolicy approvalPolicy;
        private final BranchProtectionPolicy branchPolicy;

        MergeEligibilityService(
            ApprovalPolicy approvalPolicy,
            BranchProtectionPolicy branchPolicy
        ) {
            this.approvalPolicy = Objects.requireNonNull(approvalPolicy);
            this.branchPolicy = Objects.requireNonNull(branchPolicy);
        }

        MergeDecision evaluate(
            PullRequest pullRequest,
            User repositoryOwner,
            MergeStrategy strategy
        ) {
            Objects.requireNonNull(pullRequest);
            Objects.requireNonNull(repositoryOwner);
            Objects.requireNonNull(strategy);

            if (pullRequest.state() != PullRequestState.OPEN) {
                return reject(
                    DecisionCode.INVALID_STATE,
                    "Pull Request is not open",
                    0
                );
            }

            if (pullRequest.draft()) {
                return reject(
                    DecisionCode.INVALID_STATE,
                    "Draft Pull Request cannot be merged",
                    0
                );
            }

            if (pullRequest.sourceBranch().equals(
                pullRequest.targetBranch()
            )) {
                return reject(
                    DecisionCode.INVALID_STATE,
                    "Source and target branches must differ",
                    0
                );
            }

            if (pullRequest.mergeConflict()) {
                return reject(
                    DecisionCode.MERGE_CONFLICT,
                    "Merge conflicts exist",
                    0
                );
            }

            if (!pullRequest.baseSynchronized()) {
                return reject(
                    DecisionCode.MERGE_CONFLICT,
                    "Source branch is not synchronized with target",
                    0
                );
            }

            if (!branchPolicy.protects(pullRequest.targetBranch())) {
                return reject(
                    DecisionCode.BRANCH_PROTECTION,
                    "Target branch is outside configured protection",
                    0
                );
            }

            if (!branchPolicy.allows(strategy)) {
                return reject(
                    DecisionCode.BRANCH_PROTECTION,
                    "Merge strategy is prohibited",
                    0
                );
            }

            Set<UserId> approvedReviewers = new HashSet<>();
            boolean changesRequested = false;
            boolean latestApproved = false;

            for (Review review : pullRequest.reviews()) {
                if (review.state() == ReviewState.CHANGES_REQUESTED) {
                    changesRequested = true;
                }

                if (review.state() == ReviewState.APPROVED) {
                    if (
                        approvalPolicy instanceof StandardApprovalPolicy policy &&
                        policy.preventSelfApproval() &&
                        review.reviewerId().equals(repositoryOwner.id())
                    ) {
                        continue;
                    }

                    approvedReviewers.add(review.reviewerId());

                    if (review.commitHash().equals(
                        pullRequest.sourceCommit()
                    )) {
                        latestApproved = true;
                    }
                }
            }

            if (changesRequested) {
                return reject(
                    DecisionCode.CHANGES_REQUESTED,
                    "An active reviewer requested changes",
                    approvedReviewers.size()
                );
            }

            if (approvedReviewers.size() <
                approvalPolicy.requiredApprovals()) {

                return reject(
                    DecisionCode.INSUFFICIENT_APPROVALS,
                    "Required distinct approvals are missing",
                    approvedReviewers.size()
                );
            }

            if (
                approvalPolicy.requireLatestCommitApproval() &&
                !latestApproved
            ) {
                return reject(
                    DecisionCode.STALE_APPROVALS,
                    "No approval applies to the latest source commit",
                    approvedReviewers.size()
                );
            }

            if (branchPolicy.requireChecks()) {
                if (pullRequest.checks().isEmpty()) {
                    return reject(
                        DecisionCode.PENDING_CHECKS,
                        "Required status checks are absent",
                        approvedReviewers.size()
                    );
                }

                for (StatusCheck check : pullRequest.checks()) {
                    if (check.state() == CheckState.FAILURE) {
                        return reject(
                            DecisionCode.FAILED_CHECKS,
                            "A status check failed: " + check.name(),
                            approvedReviewers.size()
                        );
                    }

                    if (check.state() == CheckState.PENDING) {
                        return reject(
                            DecisionCode.PENDING_CHECKS,
                            "A status check is pending: " + check.name(),
                            approvedReviewers.size()
                        );
                    }

                    if (!check.commitHash().equals(
                        pullRequest.sourceCommit()
                    )) {
                        return reject(
                            DecisionCode.STALE_APPROVALS,
                            "Status check references an outdated commit",
                            approvedReviewers.size()
                        );
                    }
                }
            }

            if (branchPolicy.requireResolvedDiscussions()) {
                boolean unresolved = pullRequest.discussions()
                    .stream()
                    .anyMatch(discussion -> !discussion.resolved());

                if (unresolved) {
                    return reject(
                        DecisionCode.UNRESOLVED_DISCUSSIONS,
                        "Review discussions remain unresolved",
                        approvedReviewers.size()
                    );
                }
            }

            return new MergeDecision(
                true,
                DecisionCode.ELIGIBLE,
                List.of("All governance conditions satisfied"),
                approvedReviewers.size()
            );
        }

        private MergeDecision reject(
            DecisionCode code,
            String reason,
            int approvals
        ) {
            return new MergeDecision(
                false,
                code,
                List.of(reason),
                approvals
            );
        }
    }

    // ---------------------------------------------------------------
    // 12. State transition service
    // ---------------------------------------------------------------

    static class PullRequestLifecycle {

        private final Map<PullRequestId, PullRequestState> states =
            new ConcurrentHashMap<>();

        void register(PullRequestId id, PullRequestState state) {
            if (states.putIfAbsent(id, state) != null) {
                throw new IllegalStateException(
                    "Pull Request already registered"
                );
            }
        }

        void transition(
            PullRequestId id,
            PullRequestState next
        ) {
            states.compute(id, (key, current) -> {
                if (current == null) {
                    throw new IllegalArgumentException(
                        "Pull Request does not exist"
                    );
                }

                boolean permitted = switchTransition(current, next);

                if (!permitted) {
                    throw new IllegalStateException(
                        "Invalid transition: " + current + " -> " + next
                    );
                }

                return next;
            });
        }

        private boolean switchTransition(
            PullRequestState current,
            PullRequestState next
        ) {
            return switch (current) {
                case DRAFT ->
                    next == PullRequestState.OPEN ||
                    next == PullRequestState.CLOSED;

                case OPEN ->
                    next == PullRequestState.CLOSED ||
                    next == PullRequestState.MERGED;

                case CLOSED ->
                    next == PullRequestState.OPEN;

                case MERGED -> false;
            };
        }

        Optional<PullRequestState> get(PullRequestId id) {
            return Optional.ofNullable(states.get(id));
        }
    }

    // ---------------------------------------------------------------
    // 13. Executable scenario
    // ---------------------------------------------------------------

    public static void main(String[] args) {

        System.out.println(
            "\nADVANCED TYPE HINTS: JAVA 17 ENTERPRISE MODEL"
        );

        String latestCommit = "a".repeat(40);
        String targetCommit = "b".repeat(40);

        User owner = new User(
            new UserId(101),
            "repository_owner",
            true,
            Set.of("ADMIN", "OWNER")
        );

        User reviewerOne = new User(
            new UserId(102),
            "security_reviewer",
            true,
            Set.of("REVIEWER")
        );

        User reviewerTwo = new User(
            new UserId(103),
            "architecture_reviewer",
            true,
            Set.of("REVIEWER")
        );

        Repository repository = new Repository(
            new RepositoryId(501),
            "secure-platform",
            owner.id(),
            Environment.TESTING
        );

        System.out.println("\n1. Immutable domain records");
        System.out.println(repository);

        // Generic repository.
        RepositoryStore<UserId, User> users =
            new ConcurrentRepository<>();

        users.save(owner.id(), owner);
        users.save(reviewerOne.id(), reviewerOne);
        users.save(reviewerTwo.id(), reviewerTwo);

        if (users.find(owner.id()).isEmpty()) {
            throw new IllegalStateException("Owner was not stored");
        }

        System.out.println("\n2. Generic repository");
        System.out.println("Stored users: " + users.findAll().size());

        // Bounded generic lookup.
        List<AuditRecord> auditRecords = List.of(
            new AuditRecord(
                1,
                "REVIEW_SUBMITTED",
                Instant.now()
            ),
            new AuditRecord(
                2,
                "STATUS_CHECK_COMPLETED",
                Instant.now()
            )
        );

        Optional<AuditRecord> audit = findByIdentifier(
            auditRecords,
            1
        );

        System.out.println("\n3. Bounded generic lookup");
        System.out.println(audit.orElseThrow());

        // Wildcard variance.
        List<Integer> numbers = List.of(10, 20, 30);
        System.out.println("\n4. Wildcard variance");
        System.out.println("Numeric total: " + sumNumbers(numbers));

        List<Object> roleAssignments = new ArrayList<>();
        addDefaultRoles(roleAssignments);
        System.out.println(roleAssignments);

        // Runtime validation.
        requireValid(owner, userValidator());

        System.out.println("\n5. Runtime contract validation");
        System.out.println("User contract valid");

        // Policy configuration.
        ApprovalPolicy approvalPolicy =
            new StandardApprovalPolicy(2, true, true);

        BranchProtectionPolicy branchPolicy =
            new BranchProtectionPolicy(
                "main",
                true,
                true,
                true,
                true,
                true,
                true,
                false,
                EnumSet.of(
                    MergeStrategy.SQUASH,
                    MergeStrategy.REBASE
                )
            );

        MergeEligibilityService eligibilityService =
            new MergeEligibilityService(
                approvalPolicy,
                branchPolicy
            );

        PullRequest pullRequest = new PullRequest(
            new PullRequestId(9001),
            repository.id(),
            "feature/secure-auth",
            "main",
            latestCommit,
            targetCommit,
            PullRequestState.OPEN,
            false,
            false,
            true,
            List.of(
                new Review(
                    1,
                    reviewerOne.id(),
                    ReviewState.APPROVED,
                    latestCommit,
                    "Security review passed",
                    Instant.now()
                ),
                new Review(
                    2,
                    reviewerTwo.id(),
                    ReviewState.APPROVED,
                    latestCommit,
                    "Architecture review passed",
                    Instant.now()
                )
            ),
            List.of(
                new StatusCheck(
                    "unit-tests",
                    CheckState.SUCCESS,
                    latestCommit
                ),
                new StatusCheck(
                    "security-scan",
                    CheckState.SUCCESS,
                    latestCommit
                ),
                new StatusCheck(
                    "build",
                    CheckState.SUCCESS,
                    latestCommit
                )
            ),
            List.of(
                new Discussion(1, true),
                new Discussion(2, true)
            )
        );

        System.out.println("\n6. Merge eligibility");

        MergeDecision decision = eligibilityService.evaluate(
            pullRequest,
            owner,
            MergeStrategy.SQUASH
        );

        System.out.println(decision);
        if (!decision.eligible()) {
            throw new IllegalStateException(
                "Expected Pull Request to be eligible"
            );
        }

        // Failed status check.
        PullRequest failedChecks = new PullRequest(
            pullRequest.id(),
            pullRequest.repositoryId(),
            pullRequest.sourceBranch(),
            pullRequest.targetBranch(),
            pullRequest.sourceCommit(),
            pullRequest.targetCommit(),
            pullRequest.state(),
            pullRequest.draft(),
            pullRequest.mergeConflict(),
            pullRequest.baseSynchronized(),
            pullRequest.reviews(),
            List.of(
                new StatusCheck(
                    "unit-tests",
                    CheckState.FAILURE,
                    latestCommit
                )
            ),
            pullRequest.discussions()
        );

        MergeDecision blocked = eligibilityService.evaluate(
            failedChecks,
            owner,
            MergeStrategy.SQUASH
        );

        assert !blocked.eligible();
        assert blocked.code() == DecisionCode.FAILED_CHECKS;

        System.out.println("\n7. Failed check scenario");
        System.out.println(blocked);

        // Stale approval.
        PullRequest staleApproval = new PullRequest(
            pullRequest.id(),
            pullRequest.repositoryId(),
            pullRequest.sourceBranch(),
            pullRequest.targetBranch(),
            latestCommit,
            pullRequest.targetCommit(),
            pullRequest.state(),
            false,
            false,
            true,
            List.of(
                new Review(
                    1,
                    reviewerOne.id(),
                    ReviewState.APPROVED,
                    "c".repeat(40),
                    "Approved previous commit",
                    Instant.now()
                ),
                new Review(
                    2,
                    reviewerTwo.id(),
                    ReviewState.APPROVED,
                    "c".repeat(40),
                    "Approved previous commit",
                    Instant.now()
                )
            ),
            pullRequest.checks(),
            pullRequest.discussions()
        );

        MergeDecision staleDecision = eligibilityService.evaluate(
            staleApproval,
            owner,
            MergeStrategy.SQUASH
        );

        assert !staleDecision.eligible();
        assert staleDecision.code() == DecisionCode.STALE_APPROVALS;

        System.out.println("\n8. Stale approval scenario");
        System.out.println(staleDecision);

        // Explicit lifecycle transitions.
        PullRequestLifecycle lifecycle = new PullRequestLifecycle();

        lifecycle.register(
            pullRequest.id(),
            PullRequestState.DRAFT
        );

        lifecycle.transition(
            pullRequest.id(),
            PullRequestState.OPEN
        );

        lifecycle.transition(
            pullRequest.id(),
            PullRequestState.MERGED
        );

        assert lifecycle.get(pullRequest.id()).orElseThrow()
            == PullRequestState.MERGED;

        System.out.println("\n9. State transitions");
        System.out.println(lifecycle.get(pullRequest.id()).orElseThrow());

        System.out.println("\nAll Java 17 assertions passed.");
    }
}
