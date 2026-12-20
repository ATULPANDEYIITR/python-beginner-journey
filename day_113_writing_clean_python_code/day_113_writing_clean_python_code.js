"use strict";

/*
 * Day 113: Writing clean and maintainable JavaScript.
 * Run: node day_113_writing_clean_python_code.js
 *
 * The code separates parsing, validation, pure calculations, and formatting.
 * Each function has one clear responsibility and avoids mutating input data.
 */

function parseExpense(raw) {
    const description = String(raw.description ?? "").trim();
    const category = String(raw.category ?? "").trim().toLowerCase();
    const amount = Number(raw.amount);

    if (!description) throw new TypeError("description is required");
    if (!category) throw new TypeError("category is required");
    if (!Number.isFinite(amount) || amount <= 0) {
        throw new RangeError("amount must be a finite positive number");
    }

    return Object.freeze({ description, category, amount: Math.round(amount * 100) / 100 });
}

function totalExpenses(expenses) {
    return expenses.reduce((sum, expense) => sum + expense.amount, 0);
}

function totalsByCategory(expenses) {
    const totals = new Map();
    for (const expense of expenses) {
        totals.set(
            expense.category,
            (totals.get(expense.category) ?? 0) + expense.amount
        );
    }
    return new Map([...totals.entries()].sort(([left], [right]) =>
        left.localeCompare(right)
    ));
}

function formatReport(expenses) {
    const lines = ["EXPENSE SUMMARY", "=".repeat(32)];
    lines.push("Overall total: " + totalExpenses(expenses).toFixed(2));
    for (const [category, amount] of totalsByCategory(expenses)) {
        lines.push(category.padEnd(16) + amount.toFixed(2).padStart(10));
    }
    return lines.join("\n");
}

function main() {
    const rawRecords = [
        { description: "Train ticket", category: "travel", amount: "450.00" },
        { description: "Notebook", category: "office", amount: "85.50" },
        { description: "Taxi", category: "travel", amount: "220.00" }
    ];
    const expenses = rawRecords.map(parseExpense);
    console.log(formatReport(expenses));

    if (totalExpenses(expenses) !== 755.5) {
        throw new Error("Unexpected total");
    }
    if (totalsByCategory(expenses).get("travel") !== 670) {
        throw new Error("Unexpected travel total");
    }

    try {
        parseExpense({ description: "Invalid", category: "office", amount: -2 });
    } catch (error) {
        console.log("\nInvalid record rejected:", error.message);
    }
    console.log("All Day 113 checks passed.");
}

main();
