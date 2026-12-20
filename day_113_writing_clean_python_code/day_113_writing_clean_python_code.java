import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;

/**
 * Day 113: Clean Java 17 code.
 *
 * Records model immutable domain data. Small methods separate validation,
 * aggregation, and formatting so each part can be tested independently.
 */
class Day113WritingCleanPythonCode {
    record Expense(String description, String category, BigDecimal amount) {}

    static Expense createExpense(String description, String category, String rawAmount) {
        if (description == null || description.isBlank()) {
            throw new IllegalArgumentException("description is required");
        }
        if (category == null || category.isBlank()) {
            throw new IllegalArgumentException("category is required");
        }
        BigDecimal amount;
        try {
            amount = new BigDecimal(rawAmount).setScale(2, RoundingMode.HALF_UP);
        } catch (NumberFormatException error) {
            throw new IllegalArgumentException("amount must be numeric", error);
        }
        if (amount.signum() <= 0) {
            throw new IllegalArgumentException("amount must be positive");
        }
        return new Expense(description.trim(), category.trim().toLowerCase(), amount);
    }

    static BigDecimal totalExpenses(List<Expense> expenses) {
        return expenses.stream()
            .map(Expense::amount)
            .reduce(BigDecimal.ZERO, BigDecimal::add);
    }

    static Map<String, BigDecimal> totalsByCategory(List<Expense> expenses) {
        Map<String, BigDecimal> totals = new TreeMap<>();
        for (Expense expense : expenses) {
            totals.merge(expense.category(), expense.amount(), BigDecimal::add);
        }
        return totals;
    }

    static String formatReport(List<Expense> expenses) {
        StringBuilder output = new StringBuilder("EXPENSE SUMMARY\n");
        output.append("Overall total: ").append(totalExpenses(expenses)).append('\n');
        totalsByCategory(expenses).forEach((category, amount) ->
            output.append(category).append(": ").append(amount).append('\n')
        );
        return output.toString();
    }

    public static void main(String[] args) {
        List<Expense> expenses = List.of(
            createExpense("Train ticket", "travel", "450.00"),
            createExpense("Notebook", "office", "85.50"),
            createExpense("Taxi", "travel", "220.00")
        );
        System.out.print(formatReport(expenses));

        if (totalExpenses(expenses).compareTo(new BigDecimal("755.50")) != 0) {
            throw new AssertionError("unexpected total");
        }

        try {
            createExpense("Invalid", "office", "-2");
            throw new AssertionError("negative amount should be rejected");
        } catch (IllegalArgumentException expected) {
            System.out.println("Invalid record rejected: " + expected.getMessage());
        }
        System.out.println("All Day 113 checks passed.");
    }
}
