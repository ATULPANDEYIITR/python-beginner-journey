import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.regex.Pattern;

/*
 * Java 17 enterprise repository governance.
 *
 * Dataclass-equivalent design:
 * - Records for immutable data
 * - Classes for mutable aggregates
 * - Explicit constructors and validation
 * - Enums for controlled states
 * - Interfaces for policy evaluation
 * - Generic result structures
 * - Concurrent collections and synchronization
 *
 * Models Pull Requests, reviews, approvals, checks,
 * protected branches, and merge eligibility.
 */

public class DataclassGovernance {

    enum Role {
        CONTRIBUTOR,
        DEVELOPER,
        MAINTAINER,
        ADMIN
    }

    enum PRState {
        DRAFT,
        OPEN,
        CLOSED,
        MERGED
    }

    enum ReviewState {
        COMMENTED,
        APPROVED,
        CHANGES_REQUESTED,
        DISMISSED
    }

    enum CheckState {
        PENDING,
        SUCCESS,
        FAILURE,
        CANCELLED
    }

    enum MergeStrategy {
        MERGE_COMMIT,
        SQUASH,
        REBASE
    }

    static class DomainException extends RuntimeException {
        DomainException(String message) {
            super(message);
        }
    }

    static class ValidationException extends DomainException {
        ValidationException(String message) {
            super(message);
        }
    }

    static class WorkflowException extends DomainException {
        WorkflowException(String message) {
            super(message);
        }
    }

    static class AuthorizationException extends DomainException {
        AuthorizationException(String message) {
            super(message);
        }
    }

    static String requireText(String value, String field) {
        if (value == null || value.isBlank()) {
            throw new ValidationException(field + " cannot be empty.");
        }
        return value.trim();
    }

    record User(
        String id,
        String username,
        Role role,
        boolean active
    ) {
        User {
            requireText(id, "User ID");
            requireText(username, "Username");
            Objects.requireNonNull(role);
        }
    }

    record Commit(
        String id,
        String authorId,
        String message,
        List<String> files,
        List<String> parents,
        Instant createdAt
    ) {
        private static final Pattern HASH =
            Pattern.compile("[a-fA-F0-9]{7,64}");

        Commit {
            requireText(id, "Commit ID");
            requireText(authorId, "Author ID");
            requireText(message, "Commit message");

            if (!HASH.matcher(id).matches()) {
                throw new ValidationException("Invalid commit identifier.");
            }

            files = List.copyOf(files);
            parents = List.copyOf(parents);
            Objects.requireNonNull(createdAt);

            if (new HashSet<>(files).size() != files.size()) {
                throw new ValidationException("Duplicate changed files.");
            }

            files.forEach(file -> requireText(file, "File path"));
        }

        static Commit create(
            String id,
            String authorId,
            String message,
            List<String> files,
            List<String> parents
        ) {
            return new Commit(
                id,
                authorId,
                message,
                files,
                parents,
                Instant.now()
            );
        }
    }

    static final class Branch {
        private final String name;
        private final List<Commit> commits = new ArrayList<>();
        private boolean protectedBranch;
        private boolean deleted;
        private long version;

        Branch(String name) {
            this.name = requireText(name, "Branch name");
        }

        synchronized void append(Commit commit, User actor) {
            if (deleted) {
                throw new WorkflowException("Branch is deleted.");
            }

            if (protectedBranch &&
                actor.role() != Role.MAINTAINER &&
                actor.role() != Role.ADMIN) {
                throw new AuthorizationException("Direct push prohibited.");
            }

            if (commits.stream().anyMatch(
                existing -> existing.id().equals(commit.id())
            )) {
                throw new ValidationException("Duplicate commit.");
            }

            commits.add(commit);
            version++;
        }

        synchronized Commit head() {
            return commits.isEmpty() ? null : commits.getLast();
        }

        synchronized String headId() {
            Commit head = head();
            return head == null ? null : head.id();
        }

        synchronized List<Commit> commits() {
            return List.copyOf(commits);
        }

        synchronized void mergeCommit(Commit commit) {
            if (deleted) {
                throw new WorkflowException("Cannot merge into deleted branch.");
            }
            commits.add(commit);
            version++;
        }

        synchronized void setProtected(boolean value) {
            protectedBranch = value;
        }

        synchronized boolean isDeleted() {
            return deleted;
        }

        synchronized void delete() {
            if (protectedBranch) {
                throw new WorkflowException("Protected branch deletion denied.");
            }
            deleted = true;
        }

        String name() {
            return name;
        }

        synchronized long version() {
            return version;
        }
    }

    record ReviewComment(
        String id,
        String reviewerId,
        String file,
        int line,
        String body,
        boolean resolved
    ) {
        ReviewComment {
            requireText(id, "Comment ID");
            requireText(reviewerId, "Reviewer");
            requireText(file, "File");
            requireText(body, "Comment body");

            if (line < 1) {
                throw new ValidationException("Invalid line number.");
            }
        }
    }

    record Review(
        String id,
        String reviewerId,
        ReviewState state,
        String commitId,
        Instant submittedAt
    ) {
        Review {
            requireText(id, "Review ID");
            requireText(reviewerId, "Reviewer");
            Objects.requireNonNull(state);
            requireText(commitId, "Reviewed commit");
            Objects.requireNonNull(submittedAt);
        }

        static Review create(
            String reviewerId,
            ReviewState state,
            String commitId
        ) {
            return new Review(
                UUID.randomUUID().toString(),
                reviewerId,
                state,
                commitId,
                Instant.now()
            );
        }
    }

    record StatusCheck(
        String name,
        String commitId,
        CheckState state,
        String details,
        Instant completedAt
    ) {
        StatusCheck {
            requireText(name, "Check name");
            requireText(commitId, "Check commit");
            Objects.requireNonNull(state);
            Objects.requireNonNull(completedAt);
        }
    }

    record ApprovalPolicy(
        int requiredApprovals,
        boolean dismissStale,
        boolean rejectAuthorApproval
    ) {
        ApprovalPolicy {
            if (requiredApprovals < 0) {
                throw new ValidationException(
                    "Approval count cannot be negative."
                );
            }
        }
    }

    record BranchProtection(
        String branchName,
        Set<String> requiredChecks,
        ApprovalPolicy approvalPolicy,
        boolean requireResolvedConversations,
        boolean requireLinearHistory,
        boolean allowDirectPush,
        boolean allowForcePush,
        boolean allowDeletion,
        boolean enforceAdmins,
        boolean allowAdminBypass
    ) {
        BranchProtection {
            requireText(branchName, "Protected branch");
            requiredChecks = Set.copyOf(requiredChecks);
            Objects.requireNonNull(approvalPolicy);
        }
    }

    record Discussion(
        String id,
        List<ReviewComment> comments,
        boolean resolved
    ) {
        Discussion {
            requireText(id, "Discussion ID");
            comments = List.copyOf(comments);
        }
    }

    record AuditEvent(
        String id,
        String actorId,
        String action,
        String entity,
        Instant timestamp
    ) {}

    record EligibilityResult(
        boolean eligible,
        List<String> reasons,
        int approvalCount
    ) {
        EligibilityResult {
            reasons = List.copyOf(reasons);
        }
    }

    interface MergePolicy {
        EligibilityResult evaluate(
            PullRequest pr,
            Repository repository,
            User actor,
            MergeStrategy strategy
        );
    }

    static final class PullRequest {
        private final int number;
        private final String title;
        private final String authorId;
        private final String sourceBranch;
        private final String targetBranch;
        private String baseHead;
        private PRState state;
        private final Set<String> changedFiles = new HashSet<>();
        private final List<Review> reviews = new ArrayList<>();
        private final List<ReviewComment> comments = new ArrayList<>();
        private final Map<String, Discussion> discussions = new HashMap<>();
        private final Map<String, StatusCheck> checks = new HashMap<>();
        private String mergeCommit;

        PullRequest(
            int number,
            String title,
            String authorId,
            String sourceBranch,
            String targetBranch,
            String baseHead,
            boolean draft
        ) {
            if (number < 1) {
                throw new ValidationException("Invalid PR number.");
            }

            this.number = number;
            this.title = requireText(title, "PR title");
            this.authorId = requireText(authorId, "PR author");
            this.sourceBranch = requireText(sourceBranch, "Source branch");
            this.targetBranch = requireText(targetBranch, "Target branch");
            this.baseHead = baseHead;
            this.state = draft ? PRState.DRAFT : PRState.OPEN;

            if (sourceBranch.equals(targetBranch)) {
                throw new ValidationException("Branches must differ.");
            }
        }

        synchronized void submitForReview() {
            if (state != PRState.DRAFT) {
                throw new WorkflowException("PR is not a draft.");
            }
            state = PRState.OPEN;
        }

        synchronized void close() {
            if (state != PRState.OPEN) {
                throw new WorkflowException("PR cannot be closed.");
            }
            state = PRState.CLOSED;
        }

        synchronized void reopen(String newBaseHead) {
            if (state != PRState.CLOSED) {
                throw new WorkflowException("PR cannot be reopened.");
            }
            baseHead = newBaseHead;
            state = PRState.OPEN;
        }

        synchronized void addChanges(Commit commit) {
            if (state != PRState.OPEN && state != PRState.DRAFT) {
                throw new WorkflowException("PR cannot be modified.");
            }
            changedFiles.addAll(commit.files());
        }

        synchronized void addReview(Review review) {
            if (state != PRState.OPEN) {
                throw new WorkflowException("PR is not open.");
            }
            reviews.add(review);
        }

        synchronized void addComment(ReviewComment comment) {
            comments.add(comment);
        }

        synchronized void addDiscussion(Discussion discussion) {
            discussions.put(discussion.id(), discussion);
        }

        synchronized void addCheck(StatusCheck check) {
            checks.put(check.name(), check);
        }

        synchronized List<Review> reviews() {
            return List.copyOf(reviews);
        }

        synchronized List<ReviewComment> comments() {
            return List.copyOf(comments);
        }

        synchronized List<Discussion> discussions() {
            return List.copyOf(discussions.values());
        }

        synchronized Map<String, StatusCheck> checks() {
            return Map.copyOf(checks);
        }

        synchronized Set<String> changedFiles() {
            return Set.copyOf(changedFiles);
        }

        synchronized PRState state() {
            return state;
        }

        synchronized String baseHead() {
            return baseHead;
        }

        synchronized void markMerged(String commitId) {
            if (state != PRState.OPEN) {
                throw new WorkflowException("PR is not open.");
            }
            mergeCommit = commitId;
            state = PRState.MERGED;
        }

        int number() {
            return number;
        }

        String title() {
            return title;
        }

        String authorId() {
            return authorId;
        }

        String sourceBranch() {
            return sourceBranch;
        }

        String targetBranch() {
            return targetBranch;
        }

        synchronized String mergeCommit() {
            return mergeCommit;
        }
    }

    static final class Repository implements MergePolicy {
        private final String name;

        private final Map<String, User> users =
            new ConcurrentHashMap<>();

        private final Map<String, Branch> branches =
            new ConcurrentHashMap<>();

        private final Map<Integer, PullRequest> pullRequests =
            new ConcurrentHashMap<>();

        private final Map<String, BranchProtection> protections =
            new ConcurrentHashMap<>();

        private final List<AuditEvent> audit =
            java.util.Collections.synchronizedList(new ArrayList<>());

        private final AtomicInteger nextPR = new AtomicInteger(1);

        Repository(String name) {
            this.name = requireText(name, "Repository name");
        }

        void registerUser(User user) {
            if (users.putIfAbsent(user.id(), user) != null) {
                throw new ValidationException("Duplicate user.");
            }
        }

        void addBranch(Branch branch) {
            if (branches.putIfAbsent(branch.name(), branch) != null) {
                throw new ValidationException("Duplicate branch.");
            }
        }

        Branch branch(String name) {
            Branch branch = branches.get(name);
            if (branch == null) {
                throw new ValidationException("Branch not found.");
            }
            return branch;
        }

        User user(String id) {
            User user = users.get(id);
            if (user == null) {
                throw new AuthorizationException("Unknown user.");
            }
            return user;
        }

        void protect(BranchProtection policy) {
            Branch branch = branch(policy.branchName());
            branch.setProtected(true);
            protections.put(policy.branchName(), policy);
        }

        private void record(User actor, String action, String entity) {
            audit.add(new AuditEvent(
                UUID.randomUUID().toString(),
                actor.id(),
                action,
                entity,
                Instant.now()
            ));
        }

        PullRequest createPR(
            String actorId,
            String title,
            String sourceName,
            String targetName,
            boolean draft
        ) {
            User actor = user(actorId);
            Branch source = branch(sourceName);
            Branch target = branch(targetName);

            if (!actor.active()) {
                throw new AuthorizationException("Inactive contributor.");
            }

            if (source.isDeleted() || target.isDeleted()) {
                throw new WorkflowException("Branch is deleted.");
            }

            if (source.commits().isEmpty()) {
                throw new WorkflowException("Source branch is empty.");
            }

            PullRequest pr = new PullRequest(
                nextPR.getAndIncrement(),
                title,
                actorId,
                sourceName,
                targetName,
                target.headId(),
                draft
            );

            source.commits().forEach(pr::addChanges);
            pullRequests.put(pr.number(), pr);

            record(actor, "PR_CREATED", Integer.toString(pr.number()));
            return pr;
        }

        void submitReview(
            int number,
            String reviewerId,
            ReviewState state
        ) {
            PullRequest pr = pullRequests.get(number);

            if (pr == null) {
                throw new ValidationException("PR not found.");
            }

            User reviewer = user(reviewerId);

            if (!reviewer.active() ||
                reviewer.role() == Role.CONTRIBUTOR) {
                throw new AuthorizationException("Reviewer is ineligible.");
            }

            if (reviewerId.equals(pr.authorId())) {
                throw new AuthorizationException("Self-review prohibited.");
            }

            String head = branch(pr.sourceBranch()).headId();

            if (head == null) {
                throw new WorkflowException("Source branch has no commits.");
            }

            pr.addReview(Review.create(reviewerId, state, head));
            record(reviewer, "REVIEW_SUBMITTED", Integer.toString(number));
        }

        @Override
        public EligibilityResult evaluate(
            PullRequest pr,
            Repository repository,
            User actor,
            MergeStrategy strategy
        ) {
            List<String> reasons = new ArrayList<>();

            if (!actor.active()) {
                reasons.add("Merge actor is inactive.");
            }

            if (pr.state() != PRState.OPEN) {
                reasons.add("PR is not open.");
            }

            Branch source = branch(pr.sourceBranch());
            Branch target = branch(pr.targetBranch());

            if (source.isDeleted() || target.isDeleted()) {
                reasons.add("Branch unavailable.");
            }

            if (!Objects.equals(target.headId(), pr.baseHead())) {
                reasons.add("Target branch has advanced.");
            }

            BranchProtection policy = protections.get(pr.targetBranch());

            if (policy == null) {
                return new EligibilityResult(
                    reasons.isEmpty(), reasons, 0
                );
            }

            if (actor.role() == Role.ADMIN && policy.allowAdminBypass()) {
                return new EligibilityResult(
                    reasons.isEmpty(), reasons, 0
                );
            }

            if (actor.role() == Role.ADMIN && !policy.enforceAdmins()) {
                return new EligibilityResult(
                    reasons.isEmpty(), reasons, 0
                );
            }

            if (actor.role() != Role.MAINTAINER &&
                actor.role() != Role.ADMIN) {
                reasons.add("Merge permission denied.");
            }

            if (pr.state() == PRState.DRAFT) {
                reasons.add("Draft PR cannot merge.");
            }

            if (pr.changedFiles().isEmpty()) {
                reasons.add("PR contains no changes.");
            }

            if (policy.requireLinearHistory() &&
                strategy == MergeStrategy.MERGE_COMMIT) {
                reasons.add("Linear history required.");
            }

            Map<String, Review> latest = new HashMap<>();

            for (Review review : pr.reviews()) {
                latest.merge(
                    review.reviewerId(),
                    review,
                    (oldReview, newReview) ->
                        oldReview.submittedAt()
                            .isAfter(newReview.submittedAt())
                            ? oldReview : newReview
                );
            }

            Set<String> approved = new HashSet<>();

            for (Review review : latest.values()) {
                if (review.state() == ReviewState.CHANGES_REQUESTED) {
                    reasons.add(
                        "Changes requested by " + review.reviewerId()
                    );
                }

                if (review.state() != ReviewState.APPROVED) {
                    continue;
                }

                if (policy.approvalPolicy().rejectAuthorApproval() &&
                    review.reviewerId().equals(pr.authorId())) {
                    continue;
                }

                if (policy.approvalPolicy().dismissStale() &&
                    !review.commitId().equals(source.headId())) {
                    continue;
                }

                approved.add(review.reviewerId());
            }

            if (approved.size() <
                policy.approvalPolicy().requiredApprovals()) {
                reasons.add("Approval requirement not met.");
            }

            Map<String, StatusCheck> checks = pr.checks();

            for (String required : policy.requiredChecks()) {
                StatusCheck check = checks.get(required);

                if (check == null ||
                    check.state() != CheckState.SUCCESS ||
                    !check.commitId().equals(source.headId())) {
                    reasons.add("Required check missing, failed, or stale: " +
                        required);
                }
            }

            if (policy.requireResolvedConversations()) {
                boolean unresolvedDiscussion = pr.discussions()
                    .stream()
                    .anyMatch(discussion -> !discussion.resolved());

                boolean unresolvedComment = pr.comments()
                    .stream()
                    .anyMatch(comment -> !comment.resolved());

                if (unresolvedDiscussion || unresolvedComment) {
                    reasons.add("Unresolved review conversations.");
                }
            }

            return new EligibilityResult(
                reasons.isEmpty(),
                reasons,
                approved.size()
            );
        }

        synchronized Commit merge(
            int number,
            String actorId,
            MergeStrategy strategy
        ) {
            PullRequest pr = pullRequests.get(number);

            if (pr == null) {
                throw new ValidationException("PR not found.");
            }

            User actor = user(actorId);

            synchronized (pr) {
                synchronized (branch(pr.targetBranch())) {
                    EligibilityResult result = evaluate(
                        pr, this, actor, strategy
                    );

                    if (!result.eligible()) {
                        throw new WorkflowException(
                            String.join("; ", result.reasons())
                        );
                    }

                    Branch source = branch(pr.sourceBranch());
                    Branch target = branch(pr.targetBranch());

                    List<String> files = pr.changedFiles()
                        .stream()
                        .sorted()
                        .toList();

                    String payload = name + ":" +
                        number + ":" +
                        strategy + ":" +
                        source.headId() + ":" +
                        target.headId() + ":" +
                        files;

                    String commitId = UUID.nameUUIDFromBytes(
                        payload.getBytes(
                            java.nio.charset.StandardCharsets.UTF_8
                        )
                    ).toString().replace("-", "");

                    Commit commit = Commit.create(
                        commitId,
                        actorId,
                        strategy + " PR #" + number,
                        files,
                        List.of(
                            target.headId(),
                            source.headId()
                        ).stream().filter(Objects::nonNull).toList()
                    );

                    target.mergeCommit(commit);
                    pr.markMerged(commit.id());

                    record(
                        actor,
                        "PR_MERGED",
                        Integer.toString(number)
                    );

                    return commit;
                }
            }
        }

        List<AuditEvent> auditLog() {
            synchronized (audit) {
                return List.copyOf(audit);
            }
        }
    }

    public static void main(String[] args) {
        try {
            Repository repository =
                new Repository("enterprise-security-platform");

            User alice = new User(
                "u1", "alice", Role.CONTRIBUTOR, true
            );

            User bob = new User(
                "u2", "bob", Role.DEVELOPER, true
            );

            User carol = new User(
                "u3", "carol", Role.MAINTAINER, true
            );

            repository.registerUser(alice);
            repository.registerUser(bob);
            repository.registerUser(carol);

            Branch main = new Branch("main");
            Branch feature = new Branch("feature/dataclass-governance");

            Commit initial = Commit.create(
                "a100001",
                carol.id(),
                "Initialize repository",
                List.of("README.md"),
                List.of()
            );

            Commit implementation = Commit.create(
                "b200001",
                alice.id(),
                "Implement repository models",
                List.of("models.java", "governance.java"),
                List.of("a100001")
            );

            main.commits.add(initial);
            feature.commits.add(initial);
            feature.commits.add(implementation);

            repository.addBranch(main);
            repository.addBranch(feature);

            BranchProtection protection = new BranchProtection(
                "main",
                Set.of("unit-tests", "security-scan"),
                new ApprovalPolicy(1, true, true),
                true,
                true,
                false,
                false,
                false,
                true,
                false
            );

            repository.protect(protection);

            PullRequest pr = repository.createPR(
                alice.id(),
                "Introduce validated domain models",
                "feature/dataclass-governance",
                "main",
                false
            );

            repository.submitReview(
                pr.number(),
                bob.id(),
                ReviewState.APPROVED
            );

            for (String checkName :
                List.of("unit-tests", "security-scan")) {
                pr.addCheck(new StatusCheck(
                    checkName,
                    "b200001",
                    CheckState.SUCCESS,
                    "Passed",
                    Instant.now()
                ));
            }

            System.out.println("Repository: enterprise-security-platform");
            System.out.println("PR: #" + pr.number());
            System.out.println("PR state: " + pr.state());

            EligibilityResult result = repository.evaluate(
                pr,
                repository,
                carol,
                MergeStrategy.SQUASH
            );

            System.out.println("Merge eligible: " + result.eligible());
            System.out.println("Approvals: " + result.approvalCount());

            result.reasons().forEach(
                reason -> System.out.println("Blocked: " + reason)
            );

            if (!result.eligible()) {
                throw new WorkflowException("PR is not mergeable.");
            }

            Commit merged = repository.merge(
                pr.number(),
                carol.id(),
                MergeStrategy.SQUASH
            );

            System.out.println("Merge commit: " + merged.id());
            System.out.println("Final state: " + pr.state());
            System.out.println(
                "Audit events: " + repository.auditLog().size()
            );

            if (pr.state() != PRState.MERGED) {
                throw new WorkflowException("Merge state assertion failed.");
            }

            System.out.println("All assertions passed.");

        } catch (DomainException exception) {
            System.err.println(
                "Governance error: " + exception.getMessage()
            );
            System.exit(1);
        }
    }
}
