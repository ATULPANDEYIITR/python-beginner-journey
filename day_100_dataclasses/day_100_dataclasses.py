#!/usr/bin/env python3
"""
Dataclasses: A Complete Repository Governance and Pull Request Workflow.

Python 3.10+
Standard-library only.

Demonstrates:
- Dataclasses and field configuration
- Type annotations and validation
- Frozen and mutable dataclasses
- Default factories
- Inheritance and composition
- Custom serialization
- Repository and branch management
- Pull Request lifecycle
- Code reviews and review discussions
- Approval policies and stale approvals
- Branch protection and merge eligibility
- Transactions, audit events, and testing
"""

from __future__ import annotations

import json
import logging
import re
import uuid

from dataclasses import (
    dataclass,
    field,
    fields,
    asdict,
    replace,
    is_dataclass,
)
from datetime import datetime, timezone
from enum import Enum
from typing import Any, Optional


logging.basicConfig(
    level=logging.INFO,
    format="%(levelname)s: %(message)s"
)
logger = logging.getLogger("dataclass_governance")


def utc_now() -> datetime:
    return datetime.now(timezone.utc)


class DomainError(Exception):
    pass


class ValidationError(DomainError):
    pass


class WorkflowError(DomainError):
    pass


class PermissionError(DomainError):
    pass


class PRState(str, Enum):
    DRAFT = "draft"
    OPEN = "open"
    CLOSED = "closed"
    MERGED = "merged"


class ReviewState(str, Enum):
    COMMENTED = "commented"
    APPROVED = "approved"
    CHANGES_REQUESTED = "changes_requested"
    DISMISSED = "dismissed"


class CheckState(str, Enum):
    PENDING = "pending"
    SUCCESS = "success"
    FAILURE = "failure"
    CANCELLED = "cancelled"


class MergeStrategy(str, Enum):
    MERGE_COMMIT = "merge_commit"
    SQUASH = "squash"
    REBASE = "rebase"


class Role(str, Enum):
    CONTRIBUTOR = "contributor"
    DEVELOPER = "developer"
    MAINTAINER = "maintainer"
    ADMIN = "admin"


@dataclass(frozen=True, slots=True)
class Identity:
    user_id: str
    username: str
    role: Role
    active: bool = True

    def __post_init__(self) -> None:
        if not self.user_id.strip() or not self.username.strip():
            raise ValidationError("Identity fields cannot be empty.")


@dataclass(frozen=True, slots=True)
class Commit:
    commit_id: str
    author_id: str
    message: str
    timestamp: datetime = field(default_factory=utc_now)
    files_changed: tuple[str, ...] = ()

    def __post_init__(self) -> None:
        if not re.fullmatch(r"[a-f0-9]{7,40}", self.commit_id):
            raise ValidationError("Invalid commit hash.")
        if not self.message.strip():
            raise ValidationError("Commit message cannot be empty.")
        if not self.author_id.strip():
            raise ValidationError("Commit author is required.")
        if len(set(self.files_changed)) != len(self.files_changed):
            raise ValidationError("Duplicate file paths in commit.")


@dataclass
class Branch:
    name: str
    commits: list[Commit] = field(default_factory=list)
    protected: bool = False
    deleted: bool = False
    version: int = 0

    def __post_init__(self) -> None:
        if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._/-]*", self.name):
            raise ValidationError("Invalid branch name.")

    @property
    def head(self) -> Optional[Commit]:
        return self.commits[-1] if self.commits else None

    @property
    def head_id(self) -> Optional[str]:
        return self.head.commit_id if self.head else None

    def append_commit(self, commit: Commit, actor: Identity) -> None:
        if self.deleted:
            raise WorkflowError("Cannot commit to a deleted branch.")
        if self.protected and actor.role not in (Role.MAINTAINER, Role.ADMIN):
            raise PermissionError("Protected branch rejects direct commits.")
        if any(c.commit_id == commit.commit_id for c in self.commits):
            raise ValidationError("Duplicate commit.")
        self.commits.append(commit)
        self.version += 1


@dataclass(frozen=True, slots=True)
class ReviewComment:
    comment_id: str
    reviewer_id: str
    file_path: str
    line_number: int
    body: str
    resolved: bool = False

    def __post_init__(self) -> None:
        if self.line_number < 1:
            raise ValidationError("Line numbers start at one.")
        if not self.body.strip():
            raise ValidationError("Comment cannot be empty.")


@dataclass
class ReviewDiscussion:
    discussion_id: str
    comments: list[ReviewComment] = field(default_factory=list)
    resolved: bool = False

    def add_comment(self, comment: ReviewComment) -> None:
        if self.resolved:
            raise WorkflowError("Discussion is already resolved.")
        self.comments.append(comment)

    def resolve(self, actor: Identity) -> None:
        if actor.role not in (Role.DEVELOPER, Role.MAINTAINER, Role.ADMIN):
            raise PermissionError("Insufficient permission to resolve discussion.")
        self.resolved = True


@dataclass(frozen=True, slots=True)
class Review:
    review_id: str
    reviewer_id: str
    state: ReviewState
    commit_id: str
    submitted_at: datetime = field(default_factory=utc_now)


@dataclass(frozen=True, slots=True)
class StatusCheck:
    name: str
    commit_id: str
    state: CheckState
    details: str = ""
    updated_at: datetime = field(default_factory=utc_now)


@dataclass(frozen=True, slots=True)
class ApprovalPolicy:
    required_approvals: int = 1
    require_distinct_authors: bool = True
    dismiss_stale_approvals: bool = True
    allow_author_approval: bool = False

    def __post_init__(self) -> None:
        if self.required_approvals < 0:
            raise ValidationError("Approval count cannot be negative.")


@dataclass(frozen=True, slots=True)
class BranchProtection:
    branch_name: str
    required_checks: frozenset[str] = frozenset()
    require_pull_request: bool = True
    require_resolved_conversations: bool = True
    require_linear_history: bool = False
    allow_force_push: bool = False
    allow_deletion: bool = False
    allow_direct_push: bool = False
    enforce_for_administrators: bool = True
    allow_administrator_bypass: bool = False
    approval_policy: ApprovalPolicy = field(
        default_factory=ApprovalPolicy
    )


@dataclass
class PullRequest:
    number: int
    title: str
    author_id: str
    source_branch: str
    target_branch: str
    base_head_id: Optional[str]
    state: PRState = PRState.OPEN
    draft: bool = False
    reviews: list[Review] = field(default_factory=list)
    comments: list[ReviewComment] = field(default_factory=list)
    discussions: list[ReviewDiscussion] = field(default_factory=list)
    checks: dict[str, StatusCheck] = field(default_factory=dict)
    changes: set[str] = field(default_factory=set)
    merge_commit_id: Optional[str] = None
    merged_at: Optional[datetime] = None
    created_at: datetime = field(default_factory=utc_now)

    def __post_init__(self) -> None:
        if self.number < 1:
            raise ValidationError("Invalid Pull Request number.")
        if not self.title.strip():
            raise ValidationError("Pull Request title is required.")
        if self.source_branch == self.target_branch:
            raise ValidationError("Source and target must differ.")

    def submit_for_review(self) -> None:
        if self.state != PRState.OPEN:
            raise WorkflowError("Pull Request is not open.")
        self.draft = False

    def add_commit_changes(self, commit: Commit) -> None:
        if self.state != PRState.OPEN:
            raise WorkflowError("Cannot modify a closed Pull Request.")
        self.changes.update(commit.files_changed)

    def add_review(self, review: Review) -> None:
        if self.state != PRState.OPEN:
            raise WorkflowError("Pull Request is not open.")
        self.reviews.append(review)

    def add_comment(self, comment: ReviewComment) -> None:
        if self.state != PRState.OPEN:
            raise WorkflowError("Pull Request is not open.")
        self.comments.append(comment)

    def add_discussion(self, discussion: ReviewDiscussion) -> None:
        if self.state != PRState.OPEN:
            raise WorkflowError("Pull Request is not open.")
        self.discussions.append(discussion)

    def close(self) -> None:
        if self.state != PRState.OPEN:
            raise WorkflowError("Only open Pull Requests can close.")
        self.state = PRState.CLOSED

    def reopen(self, new_base_head: Optional[str]) -> None:
        if self.state != PRState.CLOSED:
            raise WorkflowError("Only closed Pull Requests can reopen.")
        self.state = PRState.OPEN
        self.base_head_id = new_base_head

    def synchronize_base(self, new_base_head: Optional[str]) -> None:
        if self.state != PRState.OPEN:
            raise WorkflowError("Pull Request must be open.")
        self.base_head_id = new_base_head

    def set_check(self, check: StatusCheck) -> None:
        if self.state != PRState.OPEN:
            raise WorkflowError("Cannot update a closed Pull Request.")
        self.checks[check.name] = check


@dataclass(frozen=True)
class AuditEvent:
    event_id: str
    action: str
    actor_id: str
    entity: str
    timestamp: datetime = field(default_factory=utc_now)
    metadata: dict[str, Any] = field(default_factory=dict)


@dataclass
class Repository:
    name: str
    owner_id: str
    users: dict[str, Identity] = field(default_factory=dict)
    branches: dict[str, Branch] = field(default_factory=dict)
    pull_requests: dict[int, PullRequest] = field(default_factory=dict)
    protections: dict[str, BranchProtection] = field(default_factory=dict)
    audit_log: list[AuditEvent] = field(default_factory=list)
    next_pr_number: int = 1

    def register_user(self, identity: Identity) -> None:
        if identity.user_id in self.users:
            raise ValidationError("User already exists.")
        self.users[identity.user_id] = identity

    def add_branch(self, branch: Branch) -> None:
        if branch.name in self.branches:
            raise ValidationError("Branch already exists.")
        self.branches[branch.name] = branch

    def protect_branch(self, policy: BranchProtection) -> None:
        if policy.branch_name not in self.branches:
            raise ValidationError("Protected branch does not exist.")
        self.protections[policy.branch_name] = policy
        self.branches[policy.branch_name].protected = True

    def _audit(self, actor: Identity, action: str, entity: str) -> None:
        self.audit_log.append(
            AuditEvent(
                event_id=str(uuid.uuid4()),
                action=action,
                actor_id=actor.user_id,
                entity=entity,
            )
        )

    def create_pull_request(
        self,
        actor: Identity,
        title: str,
        source: str,
        target: str,
        draft: bool = False,
    ) -> PullRequest:
        if actor.user_id not in self.users:
            raise PermissionError("User is not registered.")
        if not actor.active:
            raise PermissionError("Inactive user.")
        if source not in self.branches or target not in self.branches:
            raise ValidationError("Source or target branch does not exist.")

        source_branch = self.branches[source]
        target_branch = self.branches[target]

        if source_branch.deleted or target_branch.deleted:
            raise WorkflowError("Cannot use a deleted branch.")
        if not source_branch.commits:
            raise WorkflowError("Source branch has no commits.")

        pr = PullRequest(
            number=self.next_pr_number,
            title=title,
            author_id=actor.user_id,
            source_branch=source,
            target_branch=target,
            base_head_id=target_branch.head_id,
            draft=draft,
        )

        for commit in source_branch.commits:
            pr.add_commit_changes(commit)

        self.pull_requests[pr.number] = pr
        self.next_pr_number += 1
        self._audit(actor, "pull_request_created", str(pr.number))
        return pr

    def submit_review(
        self,
        pr_number: int,
        reviewer: Identity,
        state: ReviewState,
    ) -> Review:
        pr = self.pull_requests[pr_number]

        if pr.state != PRState.OPEN:
            raise WorkflowError("Pull Request is not open.")
        if reviewer.user_id not in self.users or not reviewer.active:
            raise PermissionError("Reviewer is not active or registered.")
        if reviewer.role not in (Role.DEVELOPER, Role.MAINTAINER, Role.ADMIN):
            raise PermissionError("Reviewer is not eligible.")
        if reviewer.user_id == pr.author_id:
            raise PermissionError("Self-review is prohibited.")

        review = Review(
            review_id=str(uuid.uuid4()),
            reviewer_id=reviewer.user_id,
            state=state,
            commit_id=self.branches[pr.source_branch].head_id or "",
        )

        pr.add_review(review)
        self._audit(reviewer, "review_submitted", str(pr_number))
        return review

    def evaluate_merge(
        self,
        pr: PullRequest,
        strategy: MergeStrategy,
        actor: Identity,
    ) -> tuple[bool, list[str]]:
        reasons: list[str] = []

        if pr.state != PRState.OPEN:
            reasons.append("Pull Request is not open.")
            return False, reasons

        if pr.draft:
            reasons.append("Draft Pull Request cannot merge.")

        source = self.branches[pr.source_branch]
        target = self.branches[pr.target_branch]
        policy = self.protections.get(pr.target_branch)

        if source.deleted or target.deleted:
            reasons.append("Source or target branch is deleted.")

        if target.head_id != pr.base_head_id:
            reasons.append("Target branch changed; synchronize the base.")

        if policy is None:
            return not reasons, reasons

        if actor.user_id not in self.users or not actor.active:
            reasons.append("Merge actor is not registered and active.")

        if actor.role not in (Role.MAINTAINER, Role.ADMIN):
            reasons.append("Merge actor lacks merge permission.")

        if actor.role == Role.ADMIN and policy.allow_administrator_bypass:
            return not reasons, reasons

        if actor.role == Role.ADMIN and not policy.enforce_for_administrators:
            return not reasons, reasons

        if not policy.require_pull_request:
            pass

        current_head = source.head_id

        approved_reviewers: set[str] = set()
        changes_requested: set[str] = set()

        latest_reviews: dict[str, Review] = {}
        for review in pr.reviews:
            previous = latest_reviews.get(review.reviewer_id)
            if previous is None or review.submitted_at > previous.submitted_at:
                latest_reviews[review.reviewer_id] = review

        for reviewer_id, review in latest_reviews.items():
            if review.state == ReviewState.CHANGES_REQUESTED:
                changes_requested.add(reviewer_id)

            if review.state != ReviewState.APPROVED:
                continue

            if (
                policy.approval_policy.dismiss_stale_approvals
                and review.commit_id != current_head
            ):
                continue

            if (
                not policy.approval_policy.allow_author_approval
                and reviewer_id == pr.author_id
            ):
                continue

            approved_reviewers.add(reviewer_id)

        if changes_requested:
            reasons.append("Changes have been requested.")

        if (
            len(approved_reviewers)
            < policy.approval_policy.required_approvals
        ):
            reasons.append(
                f"Insufficient approvals: "
                f"{len(approved_reviewers)}/"
                f"{policy.approval_policy.required_approvals}."
            )

        for check_name in policy.required_checks:
            check = pr.checks.get(check_name)

            if check is None or check.state != CheckState.SUCCESS:
                reasons.append(f"Required check failed or missing: {check_name}")

            elif check.commit_id != current_head:
                reasons.append(f"Check is stale: {check_name}")

        if policy.require_resolved_conversations:
            unresolved = [
                discussion
                for discussion in pr.discussions
                if not discussion.resolved
            ]
            unresolved.extend(
                discussion
                for discussion in pr.discussions
                if not discussion.resolved
            )

            if unresolved or any(not c.resolved for c in pr.comments):
                reasons.append("Unresolved review conversations exist.")

        if strategy == MergeStrategy.MERGE_COMMIT and policy.require_linear_history:
            reasons.append("Merge commit violates linear-history policy.")

        if not pr.changes:
            reasons.append("Pull Request contains no file changes.")

        return not reasons, reasons

    def merge(
        self,
        pr_number: int,
        actor: Identity,
        strategy: MergeStrategy,
    ) -> Commit:
        pr = self.pull_requests[pr_number]

        eligible, reasons = self.evaluate_merge(pr, strategy, actor)

        if not eligible:
            raise WorkflowError("; ".join(reasons))

        source = self.branches[pr.source_branch]
        target = self.branches[pr.target_branch]

        source_commits = source.commits

        if strategy == MergeStrategy.MERGE_COMMIT:
            message = f"Merge PR #{pr.number}: {pr.title}"
            files = tuple(sorted(pr.changes))
            parents = [target.head_id, source.head_id]
        elif strategy == MergeStrategy.SQUASH:
            message = f"Squash PR #{pr.number}: {pr.title}"
            files = tuple(sorted(pr.changes))
            parents = [target.head_id, source.head_id]
        else:
            message = f"Rebase PR #{pr.number}: {pr.title}"
            files = tuple(sorted(pr.changes))
            parents = [target.head_id, source.head_id]

        if not source_commits:
            raise WorkflowError("Source branch is empty.")

        # A deterministic demonstration hash. Production systems must use
        # the repository's actual content-addressed commit implementation.
        raw = f"{pr.number}:{message}:{parents}:{files}:{uuid.uuid4()}"
        import hashlib
        commit_id = hashlib.sha1(raw.encode()).hexdigest()

        merge_commit = Commit(
            commit_id=commit_id,
            author_id=actor.user_id,
            message=message,
            files_changed=files,
        )

        # Validate first, then mutate the target branch and PR state.
        target.commits.append(merge_commit)
        target.version += 1

        pr.state = PRState.MERGED
        pr.merge_commit_id = merge_commit.commit_id
        pr.merged_at = utc_now()

        self._audit(actor, "pull_request_merged", str(pr.number))
        return merge_commit


def serialize_dataclass(instance: Any) -> dict[str, Any]:
    """Serialize dataclasses without exposing arbitrary object attributes."""
    if not is_dataclass(instance) or isinstance(instance, type):
        raise TypeError("Expected a dataclass instance.")

    def normalize(value: Any) -> Any:
        if isinstance(value, Enum):
            return value.value
        if isinstance(value, datetime):
            return value.isoformat()
        if is_dataclass(value) and not isinstance(value, type):
            return {
                item.name: normalize(getattr(value, item.name))
                for item in fields(value)
            }
        if isinstance(value, dict):
            return {str(k): normalize(v) for k, v in value.items()}
        if isinstance(value, (list, tuple, set, frozenset)):
            return [normalize(v) for v in value]
        return value

    return normalize(instance)


def demonstrate_dataclass_features() -> None:
    """Exercise dataclass-specific functionality."""
    policy = ApprovalPolicy(required_approvals=2)

    relaxed_policy = replace(policy, required_approvals=1)

    assert policy.required_approvals == 2
    assert relaxed_policy.required_approvals == 1

    identity = Identity("u1", "developer", Role.DEVELOPER)

    assert is_dataclass(identity)
    assert len(fields(identity)) == 4

    try:
        Identity("", "invalid", Role.DEVELOPER)
    except ValidationError:
        pass
    else:
        raise AssertionError("Identity validation failed.")


def build_demo() -> Repository:
    repo = Repository(name="secure-platform", owner_id="u3")

    contributor = Identity("u1", "alice", Role.CONTRIBUTOR)
    developer = Identity("u2", "bob", Role.DEVELOPER)
    maintainer = Identity("u3", "carol", Role.MAINTAINER)
    reviewer = Identity("u4", "david", Role.DEVELOPER)

    for user in (contributor, developer, maintainer, reviewer):
        repo.register_user(user)

    main = Branch("main")
    feature = Branch("feature/dataclass-validation")

    initial = Commit(
        "a100001",
        "u3",
        "Initial repository",
        files_changed=("README.md",),
    )

    feature_commit = Commit(
        "b200001",
        "u1",
        "Add validation and domain models",
        files_changed=("models.py", "validation.py"),
    )

    main.commits.append(initial)
    feature.commits.append(initial)
    feature.commits.append(feature_commit)

    repo.add_branch(main)
    repo.add_branch(feature)

    repo.protect_branch(
        BranchProtection(
            branch_name="main",
            required_checks=frozenset({"unit-tests", "security-scan"}),
            require_resolved_conversations=True,
            require_linear_history=True,
            approval_policy=ApprovalPolicy(
                required_approvals=1,
                dismiss_stale_approvals=True,
            ),
        )
    )

    pr = repo.create_pull_request(
        contributor,
        "Introduce validated dataclass models",
        "feature/dataclass-validation",
        "main",
        draft=True,
    )

    pr.submit_for_review()

    comment = ReviewComment(
        str(uuid.uuid4()),
        reviewer.user_id,
        "models.py",
        24,
        "Validate identifiers before storing them.",
    )

    pr.add_comment(comment)

    discussion = ReviewDiscussion("discussion-1")
    discussion.add_comment(comment)
    discussion.resolve(maintainer)
    pr.add_discussion(discussion)

    repo.submit_review(pr.number, reviewer, ReviewState.APPROVED)

    for check_name in ("unit-tests", "security-scan"):
        pr.set_check(
            StatusCheck(
                check_name,
                feature.head_id or "",
                CheckState.SUCCESS,
                "Completed successfully",
            )
        )

    return repo


def main() -> None:
    demonstrate_dataclass_features()

    repo = build_demo()
    pr = repo.pull_requests[1]
    maintainer = repo.users["u3"]

    eligible, reasons = repo.evaluate_merge(
        pr,
        MergeStrategy.SQUASH,
        maintainer,
    )

    print("Dataclass Repository Governance")
    print("=" * 45)
    print("Repository:", repo.name)
    print("Pull Request:", pr.number, pr.title)
    print("State:", pr.state.value)
    print("Changed files:", sorted(pr.changes))
    print("Merge eligible:", eligible)
    print("Eligibility reasons:", reasons)

    assert eligible, "Demonstration PR should be eligible."

    merge_commit = repo.merge(
        pr.number,
        maintainer,
        MergeStrategy.SQUASH,
    )

    print("Merged commit:", merge_commit.commit_id)
    print("Final state:", pr.state.value)

    document = serialize_dataclass(pr)
    print("Serialized Pull Request:")
    print(json.dumps(document, indent=2))

    assert pr.state == PRState.MERGED
    assert repo.branches["main"].head_id == merge_commit.commit_id

    logger.info("All assertions passed.")


if __name__ == "__main__":
    try:
        main()
    except (DomainError, KeyError, ValueError) as exc:
        logger.error("Execution failed: %s", exc)
        raise
