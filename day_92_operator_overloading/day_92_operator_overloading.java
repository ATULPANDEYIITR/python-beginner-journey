import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.ArrayList;
import java.util.Collections;
import java.util.EnumMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;

/*
 * Operator Overloading: Java 17 Enterprise Perspective
 *
 * Java does not permit user-defined operator overloading.
 * Explicit domain methods provide controlled alternatives.
 */

public class OperatorOverloading {

    static class DomainException extends RuntimeException {
        DomainException(String message) {
            super(message);
        }
    }

    static class CurrencyMismatchException extends DomainException {
        CurrencyMismatchException(String message) {
            super(message);
        }
    }

    static final class Money implements Comparable<Money> {
        private final BigDecimal amount;
        private final String currency;

        Money(BigDecimal amount, String currency) {
            this.amount = Objects.requireNonNull(amount)
                    .setScale(2, RoundingMode.HALF_EVEN);

            if (currency == null || !currency.matches("[A-Z]{3}")) {
                throw new IllegalArgumentException("Invalid currency.");
            }

            this.currency = currency;
        }

        Money(String amount) {
            this(new BigDecimal(amount), "INR");
        }

        private void validateCurrency(Money other) {
            Objects.requireNonNull(other);

            if (!currency.equals(other.currency)) {
                throw new CurrencyMismatchException(
                        "Currency mismatch: " + currency +
                        " and " + other.currency
                );
            }
        }

        Money add(Money other) {
            validateCurrency(other);
            return new Money(amount.add(other.amount), currency);
        }

        Money subtract(Money other) {
            validateCurrency(other);
            return new Money(amount.subtract(other.amount), currency);
        }

        Money multiply(BigDecimal factor) {
            Objects.requireNonNull(factor);
            return new Money(amount.multiply(factor), currency);
        }

        Money divide(BigDecimal divisor) {
            Objects.requireNonNull(divisor);

            if (divisor.compareTo(BigDecimal.ZERO) == 0) {
                throw new ArithmeticException("Division by zero.");
            }

            return new Money(
                    amount.divide(divisor, 2, RoundingMode.HALF_EVEN),
                    currency
            );
        }

        @Override
        public int compareTo(Money other) {
            validateCurrency(other);
            return amount.compareTo(other.amount);
        }

        @Override
        public boolean equals(Object object) {
            if (this == object) return true;
            if (!(object instanceof Money other)) return false;

            return amount.compareTo(other.amount) == 0 &&
                    currency.equals(other.currency);
        }

        @Override
        public int hashCode() {
            return Objects.hash(amount.stripTrailingZeros(), currency);
        }

        @Override
        public String toString() {
            return currency + " " + amount.toPlainString();
        }
    }

    record Vector(List<Double> values) {

        Vector {
            Objects.requireNonNull(values);

            if (values.isEmpty()) {
                throw new IllegalArgumentException(
                        "Vector cannot be empty."
                );
            }

            values = List.copyOf(values);

            for (double value : values) {
                if (!Double.isFinite(value)) {
                    throw new IllegalArgumentException(
                            "Vector elements must be finite."
                    );
                }
            }
        }

        private void validateDimension(Vector other) {
            Objects.requireNonNull(other);

            if (values.size() != other.values.size()) {
                throw new DomainException(
                        "Vector dimensions do not match."
                );
            }
        }

        Vector add(Vector other) {
            validateDimension(other);

            List<Double> result = new ArrayList<>();

            for (int i = 0; i < values.size(); i++) {
                result.add(values.get(i) + other.values.get(i));
            }

            return new Vector(result);
        }

        Vector subtract(Vector other) {
            validateDimension(other);

            List<Double> result = new ArrayList<>();

            for (int i = 0; i < values.size(); i++) {
                result.add(values.get(i) - other.values.get(i));
            }

            return new Vector(result);
        }

        Vector scale(double factor) {
            if (!Double.isFinite(factor)) {
                throw new IllegalArgumentException("Invalid scalar.");
            }

            return new Vector(
                    values.stream()
                            .map(value -> value * factor)
                            .toList()
            );
        }

        double dot(Vector other) {
            validateDimension(other);

            double result = 0;

            for (int i = 0; i < values.size(); i++) {
                result += values.get(i) * other.values.get(i);
            }

            return result;
        }

        double magnitude() {
            return Math.sqrt(
                    values.stream()
                            .mapToDouble(value -> value * value)
                            .sum()
            );
        }
    }

    enum ReviewState {
        PENDING,
        APPROVED,
        CHANGES_REQUESTED,
        DISMISSED
    }

    enum CheckState {
        PENDING,
        PASSED,
        FAILED
    }

    enum PullRequestState {
        DRAFT,
        OPEN,
        MERGED,
        CLOSED
    }

    record Reviewer(String username, boolean active, boolean authorized) {
        Reviewer {
            if (username == null || username.isBlank()) {
                throw new IllegalArgumentException(
                        "Reviewer username is required."
                );
            }
        }
    }

    record ReviewDecision(
            String reviewer,
            ReviewState state,
            boolean stale
    ) {}

    record ProtectionPolicy(
            int requiredApprovals,
            boolean requireTests,
            boolean requireSecurityCheck,
            boolean requireResolvedConversations,
            boolean requireLinearHistory
    ) {
        ProtectionPolicy {
            if (requiredApprovals < 0) {
                throw new IllegalArgumentException(
                        "Approval count cannot be negative."
                );
            }
        }
    }

    static final class PullRequest {
        private final String id = UUID.randomUUID().toString();
        private final String sourceBranch;
        private final String targetBranch;

        private PullRequestState state = PullRequestState.DRAFT;

        private final Map<String, ReviewDecision> reviews =
                new java.util.HashMap<>();

        private final Map<String, CheckState> checks =
                new java.util.HashMap<>();

        private final Set<String> reviewers = new HashSet<>();

        private boolean conversationsResolved;
        private boolean linearHistory = true;

        PullRequest(String sourceBranch, String targetBranch) {
            if (sourceBranch == null || targetBranch == null ||
                    sourceBranch.isBlank() || targetBranch.isBlank()) {
                throw new IllegalArgumentException(
                        "Both branches are required."
                );
            }

            if (sourceBranch.equals(targetBranch)) {
                throw new IllegalArgumentException(
                        "Source and target branches must differ."
                );
            }

            this.sourceBranch = sourceBranch;
            this.targetBranch = targetBranch;
        }

        void markReady() {
            if (state != PullRequestState.DRAFT) {
                throw new DomainException("Request is not a draft.");
            }

            state = PullRequestState.OPEN;
        }

        void assignReviewer(Reviewer reviewer) {
            if (!reviewer.active() || !reviewer.authorized()) {
                throw new DomainException(
                        "Reviewer is not eligible."
                );
            }

            reviewers.add(reviewer.username());
        }

        void recordReview(ReviewDecision decision) {
            if (state != PullRequestState.OPEN) {
                throw new DomainException(
                        "Reviews require an open request."
                );
            }

            if (!reviewers.contains(decision.reviewer())) {
                throw new DomainException(
                        "Reviewer has not been assigned."
                );
            }

            reviews.put(decision.reviewer(), decision);
        }

        void setCheck(String name, CheckState status) {
            if (state != PullRequestState.OPEN) {
                throw new DomainException(
                        "Checks require an open request."
                );
            }

            checks.put(name, status);
        }

        void setConversationsResolved(boolean resolved) {
            conversationsResolved = resolved;
        }

        void setLinearHistory(boolean value) {
            linearHistory = value;
        }

        int eligibleApprovals() {
            return (int) reviews.values().stream()
                    .filter(review ->
                            review.state() == ReviewState.APPROVED &&
                            !review.stale()
                    )
                    .count();
        }

        List<String> evaluate(ProtectionPolicy policy) {
            List<String> failures = new ArrayList<>();

            if (state != PullRequestState.OPEN) {
                failures.add("Pull request is not open.");
            }

            if (eligibleApprovals() < policy.requiredApprovals()) {
                failures.add("Insufficient eligible approvals.");
            }

            if (policy.requireTests() &&
                    checks.get("tests") != CheckState.PASSED) {
                failures.add("Required tests have not passed.");
            }

            if (policy.requireSecurityCheck() &&
                    checks.get("security") != CheckState.PASSED) {
                failures.add("Security check has not passed.");
            }

            if (policy.requireResolvedConversations() &&
                    !conversationsResolved) {
                failures.add("Conversations remain unresolved.");
            }

            if (policy.requireLinearHistory() && !linearHistory) {
                failures.add("Linear history is required.");
            }

            if (checks.values().stream()
                    .anyMatch(status -> status != CheckState.PASSED)) {
                failures.add("One or more status checks are incomplete.");
            }

            return List.copyOf(failures);
        }

        void merge(ProtectionPolicy policy) {
            List<String> failures = evaluate(policy);

            if (!failures.isEmpty()) {
                throw new DomainException(
                        "Merge rejected: " + String.join("; ", failures)
                );
            }

            state = PullRequestState.MERGED;
        }

        String id() {
            return id;
        }

        PullRequestState state() {
            return state;
        }
    }

    static void demonstrateMoney() {
        System.out.println("=== Monetary Calculations ===");

        Money salary = new Money("75000.50");
        Money allowance = new Money("12500.25");

        Money gross = salary.add(allowance);
        Money net = gross.subtract(new Money("5000"));

        System.out.println("Salary: " + salary);
        System.out.println("Gross: " + gross);
        System.out.println("Net: " + net);
        System.out.println("Double net: " +
                net.multiply(BigDecimal.valueOf(2)));
        System.out.println("Half net: " +
                net.divide(BigDecimal.valueOf(2)));
        System.out.println("Net exceeds salary: " +
                (net.compareTo(salary) > 0));
    }

    static void demonstrateVectors() {
        System.out.println("\n=== Vector Calculations ===");

        Vector first = new Vector(List.of(3.0, 4.0, 5.0));
        Vector second = new Vector(List.of(1.0, 2.0, 3.0));

        System.out.println("Addition: " + first.add(second));
        System.out.println("Subtraction: " + first.subtract(second));
        System.out.println("Scaling: " + first.scale(2));
        System.out.println("Dot product: " + first.dot(second));
        System.out.println("Magnitude: " + first.magnitude());
    }

    static void demonstrateGovernance() {
        System.out.println("\n=== Enterprise Governance ===");

        ProtectionPolicy policy = new ProtectionPolicy(
                2,
                true,
                true,
                true,
                true
        );

        PullRequest request = new PullRequest(
                "feature/payment",
                "main"
        );

        Reviewer alice = new Reviewer("alice", true, true);
        Reviewer bob = new Reviewer("bob", true, true);

        request.assignReviewer(alice);
        request.assignReviewer(bob);
        request.markReady();

        request.recordReview(new ReviewDecision(
                "alice",
                ReviewState.APPROVED,
                false
        ));

        request.recordReview(new ReviewDecision(
                "bob",
                ReviewState.APPROVED,
                false
        ));

        request.setCheck("tests", CheckState.PASSED);
        request.setCheck("security", CheckState.PASSED);
        request.setConversationsResolved(true);
        request.setLinearHistory(true);

        System.out.println("Request ID: " + request.id());
        System.out.println("Eligible approvals: " +
                request.eligibleApprovals());
        System.out.println("Policy violations: " +
                request.evaluate(policy));

        request.merge(policy);

        System.out.println("Final state: " + request.state());
    }

    public static void main(String[] args) {
        demonstrateMoney();
        demonstrateVectors();
        demonstrateGovernance();

        System.out.println("\n=== Failure Handling ===");

        try {
            new Money("100").add(
                    new Money(new BigDecimal("100"), "USD")
            );
        } catch (CurrencyMismatchException exception) {
            System.out.println(
                    "Expected currency error: " + exception.getMessage()
            );
        }

        try {
            new Vector(List.of(1.0, 2.0)).add(
                    new Vector(List.of(1.0, 2.0, 3.0))
            );
        } catch (DomainException exception) {
            System.out.println(
                    "Expected dimension error: " + exception.getMessage()
            );
        }

        try {
            new Money("100").divide(BigDecimal.ZERO);
        } catch (ArithmeticException exception) {
            System.out.println(
                    "Expected arithmetic error: " + exception.getMessage()
            );
        }
    }
}
