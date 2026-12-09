"use strict";

/*
 * Dataclasses-inspired JavaScript domain modeling.
 * Node.js 18+
 *
 * JavaScript does not have native Python-style dataclasses.
 * This implementation uses validated classes, immutable snapshots,
 * Maps, Sets, private fields, asynchronous checks, and event listeners.
 *
 * Focus:
 * - Pull Request event lifecycle
 * - Code review and discussion processing
 * - Approval policy evaluation
 * - Stale approval detection
 * - Branch protection
 * - Asynchronous status checks
 * - Atomic merge eligibility
 * - Audit events
 */

const { createHash, randomUUID } = require("node:crypto");
const { EventEmitter } = require("node:events");

class DomainError extends Error {}
class ValidationError extends DomainError {}
class WorkflowError extends DomainError {}
class AuthorizationError extends DomainError {}

const PRState = Object.freeze({
    DRAFT: "draft",
    OPEN: "open",
    CLOSED: "closed",
    MERGED: "merged"
});

const ReviewState = Object.freeze({
    COMMENTED: "commented",
    APPROVED: "approved",
    CHANGES_REQUESTED: "changes_requested"
});

const CheckState = Object.freeze({
    PENDING: "pending",
    SUCCESS: "success",
    FAILURE: "failure"
});

const Role = Object.freeze({
    CONTRIBUTOR: "contributor",
    DEVELOPER: "developer",
    MAINTAINER: "maintainer",
    ADMIN: "admin"
});

const MergeStrategy = Object.freeze({
    MERGE: "merge",
    SQUASH: "squash",
    REBASE: "rebase"
});

function requireString(value, fieldName) {
    if (typeof value !== "string" || value.trim() === "") {
        throw new ValidationError(`${fieldName} must be a nonempty string.`);
    }
    return value.trim();
}

function requireEnum(value, allowed, fieldName) {
    if (!Object.values(allowed).includes(value)) {
        throw new ValidationError(`Invalid ${fieldName}: ${value}`);
    }
    return value;
}

function deepFreeze(value) {
    if (value && typeof value === "object" && !Object.isFrozen(value)) {
        Object.freeze(value);
        for (const child of Object.values(value)) {
            deepFreeze(child);
        }
    }
    return value;
}

class User {
    constructor({ id, username, role, active = true }) {
        this.id = requireString(id, "user ID");
        this.username = requireString(username, "username");
        this.role = requireEnum(role, Role, "role");
        this.active = Boolean(active);
        Object.freeze(this);
    }
}

class Commit {
    constructor({ id, authorId, message, files = [], parents = [] }) {
        this.id = requireString(id, "commit ID");

        if (!/^[a-f0-9]{7,40}$/i.test(this.id)) {
            throw new ValidationError("Invalid commit hash.");
        }

        this.authorId = requireString(authorId, "author ID");
        this.message = requireString(message, "commit message");

        if (!Array.isArray(files) || files.some(
            file => typeof file !== "string" || !file.trim()
        )) {
            throw new ValidationError("Invalid changed-file list.");
        }

        this.files = Object.freeze([...new Set(files)]);
        this.parents = Object.freeze([...parents]);
        this.createdAt = new Date().toISOString();
        Object.freeze(this);
    }
}

class Branch {
    constructor(name) {
        this.name = requireString(name, "branch name");
        this.commits = [];
        this.version = 0;
        this.protected = false;
        this.deleted = false;
    }

    get head() {
        return this.commits.at(-1) ?? null;
    }

    append(commit, user) {
        if (this.deleted) {
            throw new WorkflowError("Branch is deleted.");
        }

        if (this.protected &&
            ![Role.MAINTAINER, Role.ADMIN].includes(user.role)) {
            throw new AuthorizationError("Direct push is prohibited.");
        }

        if (this.commits.some(item => item.id === commit.id)) {
            throw new ValidationError("Duplicate commit.");
        }

        this.commits.push(commit);
        this.version++;
    }
}

class ReviewComment {
    constructor({ id = randomUUID(), reviewerId, file, line, body }) {
        this.id = id;
        this.reviewerId = requireString(reviewerId, "reviewer");
        this.file = requireString(file, "file");
        this.line = Number(line);
        this.body = requireString(body, "comment");

        if (!Number.isInteger(this.line) || this.line < 1) {
            throw new ValidationError("Invalid comment line.");
        }

        this.resolved = false;
    }

    resolve() {
        this.resolved = true;
    }
}

class Review {
    constructor({ reviewerId, state, commitId }) {
        this.id = randomUUID();
        this.reviewerId = requireString(reviewerId, "reviewer");
        this.state = requireEnum(state, ReviewState, "review state");
        this.commitId = requireString(commitId, "review commit");
        this.createdAt = Date.now();
    }
}

class ApprovalPolicy {
    constructor({
        requiredApprovals = 1,
        rejectAuthorApproval = true,
        dismissStale = true,
        minimumReviewerRole = Role.DEVELOPER
    } = {}) {
        if (!Number.isInteger(requiredApprovals) ||
            requiredApprovals < 0) {
            throw new ValidationError("Invalid approval requirement.");
        }

        this.requiredApprovals = requiredApprovals;
        this.rejectAuthorApproval = rejectAuthorApproval;
        this.dismissStale = dismissStale;
        this.minimumReviewerRole = minimumReviewerRole;
        Object.freeze(this);
    }
}

class BranchProtection {
    constructor({
        branch,
        requiredChecks = [],
        approvalPolicy = new ApprovalPolicy(),
        requireResolvedConversations = true,
        requireLinearHistory = false,
        allowForcePush = false,
        allowDeletion = false,
        allowDirectPush = false,
        enforceAdmins = true,
        adminBypass = false
    }) {
        this.branch = requireString(branch, "protected branch");
        this.requiredChecks = new Set(requiredChecks);
        this.approvalPolicy = approvalPolicy;
        this.requireResolvedConversations = requireResolvedConversations;
        this.requireLinearHistory = requireLinearHistory;
        this.allowForcePush = allowForcePush;
        this.allowDeletion = allowDeletion;
        this.allowDirectPush = allowDirectPush;
        this.enforceAdmins = enforceAdmins;
        this.adminBypass = adminBypass;
    }
}

class PullRequest {
    constructor({
        number,
        title,
        authorId,
        source,
        target,
        baseHead,
        draft = false
    }) {
        if (!Number.isSafeInteger(number) || number < 1) {
            throw new ValidationError("Invalid Pull Request number.");
        }

        this.number = number;
        this.title = requireString(title, "PR title");
        this.authorId = requireString(authorId, "PR author");
        this.source = requireString(source, "source branch");
        this.target = requireString(target, "target branch");

        if (source === target) {
            throw new ValidationError("Source and target must differ.");
        }

        this.baseHead = baseHead;
        this.state = draft ? PRState.DRAFT : PRState.OPEN;
        this.reviews = [];
        this.comments = [];
        this.discussions = new Map();
        this.checks = new Map();
        this.changedFiles = new Set();
        this.createdAt = new Date().toISOString();
        this.mergeCommit = null;
    }

    openDraft() {
        if (this.state !== PRState.DRAFT) {
            throw new WorkflowError("PR is not a draft.");
        }
        this.state = PRState.OPEN;
    }

    addChanges(commit) {
        if (![PRState.OPEN, PRState.DRAFT].includes(this.state)) {
            throw new WorkflowError("PR is not editable.");
        }

        commit.files.forEach(file => this.changedFiles.add(file));
    }

    addReview(review) {
        if (this.state !== PRState.OPEN) {
            throw new WorkflowError("PR is not open for review.");
        }
        this.reviews.push(review);
    }

    addComment(comment) {
        this.comments.push(comment);
    }

    addDiscussion(id) {
        this.discussions.set(id, { id, resolved: false });
    }

    resolveDiscussion(id) {
        const discussion = this.discussions.get(id);
        if (!discussion) {
            throw new ValidationError("Discussion not found.");
        }
        discussion.resolved = true;
    }

    updateCheck(name, check) {
        this.checks.set(name, check);
    }

    close() {
        if (this.state !== PRState.OPEN) {
            throw new WorkflowError("Only open PRs can close.");
        }
        this.state = PRState.CLOSED;
    }

    reopen(currentBaseHead) {
        if (this.state !== PRState.CLOSED) {
            throw new WorkflowError("Only closed PRs can reopen.");
        }
        this.baseHead = currentBaseHead;
        this.state = PRState.OPEN;
    }
}

class Repository extends EventEmitter {
    #users = new Map();
    #branches = new Map();
    #pullRequests = new Map();
    #protections = new Map();
    #audit = [];
    #nextNumber = 1;
    #mergeLock = new Set();

    constructor(name) {
        super();
        this.name = requireString(name, "repository name");
    }

    get auditLog() {
        return Object.freeze([...this.#audit]);
    }

    registerUser(user) {
        if (this.#users.has(user.id)) {
            throw new ValidationError("Duplicate user.");
        }
        this.#users.set(user.id, user);
    }

    addBranch(branch) {
        if (this.#branches.has(branch.name)) {
            throw new ValidationError("Duplicate branch.");
        }
        this.#branches.set(branch.name, branch);
    }

    protect(policy) {
        const branch = this.#branches.get(policy.branch);
        if (!branch) {
            throw new ValidationError("Branch does not exist.");
        }
        branch.protected = true;
        this.#protections.set(policy.branch, policy);
    }

    #record(actor, action, details = {}) {
        const event = deepFreeze({
            id: randomUUID(),
            actorId: actor.id,
            action,
            details: { ...details },
            timestamp: new Date().toISOString()
        });

        this.#audit.push(event);
        this.emit("audit", event);
    }

    createPullRequest(actorId, title, sourceName, targetName, draft = false) {
        const actor = this.#users.get(actorId);
        const source = this.#branches.get(sourceName);
        const target = this.#branches.get(targetName);

        if (!actor?.active) {
            throw new AuthorizationError("Inactive or unknown contributor.");
        }
        if (!source || !target || source.deleted || target.deleted) {
            throw new ValidationError("Invalid source or target.");
        }
        if (!source.head) {
            throw new WorkflowError("Source branch is empty.");
        }

        const pr = new PullRequest({
            number: this.#nextNumber++,
            title,
            authorId: actor.id,
            source: sourceName,
            target: targetName,
            baseHead: target.head?.id ?? null,
            draft
        });

        source.commits.forEach(commit => pr.addChanges(commit));

        this.#pullRequests.set(pr.number, pr);
        this.#record(actor, "pull_request_created", {
            number: pr.number
        });

        this.emit("pullRequestCreated", pr);
        return pr;
    }

    submitReview(number, reviewerId, state) {
        const pr = this.#pullRequests.get(number);
        const reviewer = this.#users.get(reviewerId);

        if (!pr || !reviewer?.active) {
            throw new AuthorizationError("Unknown reviewer or PR.");
        }

        if (pr.state !== PRState.OPEN) {
            throw new WorkflowError("PR is not open.");
        }

        if (reviewer.id === pr.authorId) {
            throw new AuthorizationError("Self-approval is prohibited.");
        }

        if (![Role.DEVELOPER, Role.MAINTAINER, Role.ADMIN]
            .includes(reviewer.role)) {
            throw new AuthorizationError("Reviewer is not eligible.");
        }

        const source = this.#branches.get(pr.source);
        const review = new Review({
            reviewerId,
            state,
            commitId: source.head.id
        });

        pr.addReview(review);
        this.#record(reviewer, "review_submitted", {
            number,
            state
        });

        return review;
    }

    async executeChecks(pr, checkFunctions) {
        if (pr.state !== PRState.OPEN) {
            throw new WorkflowError("PR is not open.");
        }

        const source = this.#branches.get(pr.source);
        const commitId = source.head.id;

        const results = await Promise.allSettled(
            checkFunctions.map(async ([name, fn]) => {
                const result = await fn(pr);

                if (typeof result !== "boolean") {
                    throw new ValidationError(
                        `Check ${name} returned an invalid result.`
                    );
                }

                return {
                    name,
                    state: result ? CheckState.SUCCESS : CheckState.FAILURE,
                    commitId
                };
            })
        );

        results.forEach((result, index) => {
            const name = checkFunctions[index][0];

            if (result.status === "fulfilled") {
                pr.updateCheck(name, result.value);
            } else {
                pr.updateCheck(name, {
                    name,
                    state: CheckState.FAILURE,
                    commitId,
                    error: "Execution failed"
                });
            }
        });

        this.emit("checksCompleted", pr);
    }

    evaluate(number, strategy, actorId) {
        const pr = this.#pullRequests.get(number);
        const actor = this.#users.get(actorId);

        const reasons = [];

        if (!pr) {
            throw new ValidationError("Pull Request not found.");
        }

        if (!actor?.active) {
            reasons.push("Merge actor is inactive or unknown.");
        }

        if (pr.state !== PRState.OPEN) {
            reasons.push("Pull Request is not open.");
        }

        if (pr.state === PRState.DRAFT) {
            reasons.push("Draft PR cannot be merged.");
        }

        if (!Object.values(MergeStrategy).includes(strategy)) {
            reasons.push("Invalid merge strategy.");
        }

        const source = this.#branches.get(pr.source);
        const target = this.#branches.get(pr.target);
        const protection = this.#protections.get(pr.target);

        if (!source || !target || source.deleted || target.deleted) {
            reasons.push("Branch unavailable.");
            return { eligible: false, reasons };
        }

        if ((target.head?.id ?? null) !== pr.baseHead) {
            reasons.push("Target branch has advanced.");
        }

        if (!protection) {
            return { eligible: reasons.length === 0, reasons };
        }

        if (!actor) {
            return { eligible: false, reasons };
        }

        if (actor.role === Role.ADMIN && protection.adminBypass) {
            return { eligible: reasons.length === 0, reasons };
        }

        if (actor.role === Role.ADMIN && !protection.enforceAdmins) {
            return { eligible: reasons.length === 0, reasons };
        }

        if (![Role.MAINTAINER, Role.ADMIN].includes(actor.role)) {
            reasons.push("Merge permission denied.");
        }

        if (pr.changedFiles.size === 0) {
            reasons.push("PR contains no changes.");
        }

        if (strategy === MergeStrategy.MERGE &&
            protection.requireLinearHistory) {
            reasons.push("Linear history prohibits merge commits.");
        }

        const latest = new Map();

        for (const review of pr.reviews) {
            const old = latest.get(review.reviewerId);
            if (!old || old.createdAt < review.createdAt) {
                latest.set(review.reviewerId, review);
            }
        }

        const policy = protection.approvalPolicy;
        const approved = new Set();

        for (const review of latest.values()) {
            if (review.state === ReviewState.CHANGES_REQUESTED) {
                reasons.push(
                    `Changes requested by ${review.reviewerId}.`
                );
            }

            if (review.state !== ReviewState.APPROVED) continue;

            if (policy.rejectAuthorApproval &&
                review.reviewerId === pr.authorId) continue;

            if (policy.dismissStale &&
                review.commitId !== source.head.id) continue;

            approved.add(review.reviewerId);
        }

        if (approved.size < policy.requiredApprovals) {
            reasons.push(
                `Insufficient approvals: ${approved.size}/` +
                `${policy.requiredApprovals}.`
            );
        }

        for (const checkName of protection.requiredChecks) {
            const check = pr.checks.get(checkName);

            if (!check ||
                check.state !== CheckState.SUCCESS ||
                check.commitId !== source.head.id) {
                reasons.push(`Required check not successful: ${checkName}.`);
            }
        }

        if (protection.requireResolvedConversations) {
            const unresolved = [...pr.discussions.values()]
                .some(item => !item.resolved);

            if (unresolved ||
                pr.comments.some(comment => !comment.resolved)) {
                reasons.push("Unresolved conversations exist.");
            }
        }

        return {
            eligible: reasons.length === 0,
            reasons,
            approvalCount: approved.size,
            requiredApprovalCount: policy.requiredApprovals
        };
    }

    async merge(number, actorId, strategy) {
        if (this.#mergeLock.has(number)) {
            throw new WorkflowError("Merge already in progress.");
        }

        this.#mergeLock.add(number);

        try {
            const result = this.evaluate(number, strategy, actorId);

            if (!result.eligible) {
                throw new WorkflowError(result.reasons.join(" "));
            }

            const pr = this.#pullRequests.get(number);
            const actor = this.#users.get(actorId);
            const target = this.#branches.get(pr.target);
            const source = this.#branches.get(pr.source);

            // Revalidate branch state immediately before mutation.
            const finalCheck = this.evaluate(number, strategy, actorId);

            if (!finalCheck.eligible) {
                throw new WorkflowError(finalCheck.reasons.join(" "));
            }

            const files = [...pr.changedFiles].sort();
            const payload = [
                pr.number,
                strategy,
                target.head?.id ?? "",
                source.head.id,
                files.join(",")
            ].join("|");

            const id = createHash("sha256")
                .update(payload)
                .digest("hex");

            const commit = new Commit({
                id,
                authorId: actor.id,
                message: `${strategy} PR #${number}: ${pr.title}`,
                files,
                parents: [target.head?.id, source.head.id]
                    .filter(Boolean)
            });

            target.commits.push(commit);
            target.version++;

            pr.mergeCommit = commit.id;
            pr.state = PRState.MERGED;

            this.#record(actor, "pull_request_merged", {
                number,
                strategy,
                commitId: commit.id
            });

            this.emit("merged", { pr, commit });
            return commit;
        } finally {
            this.#mergeLock.delete(number);
        }
    }
}

async function main() {
    const repository = new Repository("enterprise-security-platform");

    repository.on("audit", event => {
        console.log("[AUDIT]", event.action);
    });

    repository.on("merged", ({ pr, commit }) => {
        console.log("[EVENT] PR merged:", pr.number, commit.id);
    });

    const alice = new User({
        id: "u1",
        username: "alice",
        role: Role.CONTRIBUTOR
    });

    const bob = new User({
        id: "u2",
        username: "bob",
        role: Role.DEVELOPER
    });

    const carol = new User({
        id: "u3",
        username: "carol",
        role: Role.MAINTAINER
    });

    [alice, bob, carol].forEach(user =>
        repository.registerUser(user)
    );

    const main = new Branch("main");
    const feature = new Branch("feature/dataclass-models");

    const initial = new Commit({
        id: "a100001",
        authorId: carol.id,
        message: "Initialize repository",
        files: ["README.md"]
    });

    const implementation = new Commit({
        id: "b200001",
        authorId: alice.id,
        message: "Implement validated domain models",
        files: ["models.js", "policy.js"]
    });

    main.append(initial, carol);
    feature.append(initial, carol);
    feature.append(implementation, alice);

    repository.addBranch(main);
    repository.addBranch(feature);

    repository.protect(new BranchProtection({
        branch: "main",
        requiredChecks: ["unit-tests", "security-scan"],
        requireLinearHistory: true,
        approvalPolicy: new ApprovalPolicy({
            requiredApprovals: 1,
            dismissStale: true
        })
    }));

    const pr = repository.createPullRequest(
        alice.id,
        "Introduce validated domain models",
        "feature/dataclass-models",
        "main"
    );

    const comment = new ReviewComment({
        reviewerId: bob.id,
        file: "models.js",
        line: 42,
        body: "Validate the repository identifier."
    });

    pr.addComment(comment);
    comment.resolve();

    pr.addDiscussion("discussion-1");
    pr.resolveDiscussion("discussion-1");

    repository.submitReview(
        pr.number,
        bob.id,
        ReviewState.APPROVED
    );

    await repository.executeChecks(pr, [
        ["unit-tests", async () => true],
        ["security-scan", async () => true]
    ]);

    const eligibility = repository.evaluate(
        pr.number,
        MergeStrategy.SQUASH,
        carol.id
    );

    console.log("Eligibility:", eligibility);

    if (!eligibility.eligible) {
        throw new WorkflowError(eligibility.reasons.join("; "));
    }

    const merged = await repository.merge(
        pr.number,
        carol.id,
        MergeStrategy.SQUASH
    );

    console.log("Final PR state:", pr.state);
    console.log("Merge commit:", merged.id);
    console.log("Audit records:", repository.auditLog.length);
}

main().catch(error => {
    console.error("Execution failed:", error.message);
    process.exitCode = 1;
});
