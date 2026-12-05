"use strict";

/*
 * GENERATOR EXPRESSIONS: JAVASCRIPT ENGINEERING PERSPECTIVE
 *
 * JavaScript has no Python-style generator-expression syntax.
 * Generator functions, generator objects, and iterable pipelines
 * provide comparable lazy iteration behavior.
 */

const assert = require("node:assert/strict");

class PipelineError extends Error {
    constructor(message) {
        super(message);
        this.name = "PipelineError";
    }
}

class LazyPipeline {
    constructor(sourceFactory) {
        if (typeof sourceFactory !== "function") {
            throw new TypeError("Source must be a factory function");
        }

        this.sourceFactory = sourceFactory;
    }

    *[Symbol.iterator]() {
        yield* this.sourceFactory();
    }

    map(transform) {
        if (typeof transform !== "function") {
            throw new TypeError("Transform must be a function");
        }

        const source = this.sourceFactory;

        return new LazyPipeline(function* () {
            for (const value of source()) {
                yield transform(value);
            }
        });
    }

    filter(predicate) {
        if (typeof predicate !== "function") {
            throw new TypeError("Predicate must be a function");
        }

        const source = this.sourceFactory;

        return new LazyPipeline(function* () {
            for (const value of source()) {
                if (predicate(value)) {
                    yield value;
                }
            }
        });
    }

    take(limit) {
        if (!Number.isSafeInteger(limit) || limit < 0) {
            throw new RangeError("Limit must be a non-negative integer");
        }

        const source = this.sourceFactory;

        return new LazyPipeline(function* () {
            if (limit === 0) return;

            let consumed = 0;

            for (const value of source()) {
                if (consumed >= limit) break;

                consumed++;
                yield value;
            }
        });
    }

    reduce(reducer, initialValue) {
        if (typeof reducer !== "function") {
            throw new TypeError("Reducer must be a function");
        }

        let accumulator = initialValue;

        for (const value of this) {
            accumulator = reducer(accumulator, value);
        }

        return accumulator;
    }

    toArray() {
        return Array.from(this);
    }
}

function* range(start, end, step = 1) {
    if (![start, end, step].every(Number.isFinite)) {
        throw new TypeError("Range arguments must be finite numbers");
    }

    if (step === 0) {
        throw new RangeError("Step cannot be zero");
    }

    if (start < end && step < 0) {
        throw new RangeError("Step has incorrect direction");
    }

    if (start > end && step > 0) {
        throw new RangeError("Step has incorrect direction");
    }

    if (step > 0) {
        for (let value = start; value < end; value += step) {
            yield value;
        }
    } else {
        for (let value = start; value > end; value += step) {
            yield value;
        }
    }
}

function* fibonacci(limit) {
    if (!Number.isSafeInteger(limit) || limit < 0) {
        throw new RangeError("Limit must be non-negative");
    }

    let previous = 0;
    let current = 1;

    for (let index = 0; index < limit; index++) {
        yield previous;

        [previous, current] = [
            current,
            previous + current
        ];
    }
}

function createPipeline(sourceFactory) {
    return new LazyPipeline(sourceFactory);
}

function demonstrateLazyEvaluation() {
    let executions = 0;

    const pipeline = createPipeline(function* () {
        for (const value of range(1, 11)) {
            executions++;
            yield value;
        }
    })
        .filter(value => value % 2 === 0)
        .map(value => value * value)
        .take(3);

    console.log("Executions before consumption:", executions);

    console.log("Pipeline output:", pipeline.toArray());

    console.log("Executions after consumption:", executions);

    assert.equal(executions, 6);
}

function demonstrateIndependentIterations() {
    const pipeline = createPipeline(function* () {
        yield* [10, 20, 30];
    });

    console.log("First iteration:", pipeline.toArray());
    console.log("Second iteration:", pipeline.toArray());

    assert.deepEqual(pipeline.toArray(), [10, 20, 30]);
}

function demonstrateInfiniteSources() {
    function* infiniteSequence() {
        let value = 1;

        while (true) {
            yield value++;
        }
    }

    const squares = createPipeline(infiniteSequence)
        .map(value => value * value)
        .take(8);

    console.log("Bounded infinite pipeline:", squares.toArray());
}

async function* asynchronousSource(records) {
    for (const record of records) {
        await Promise.resolve();

        if (record === null || typeof record !== "object") {
            throw new PipelineError("Invalid asynchronous record");
        }

        yield record;
    }
}

async function processTransactions() {
    const transactions = [
        { id: 1, amount: 500, status: "approved" },
        { id: 2, amount: 1200, status: "pending" },
        { id: 3, amount: 800, status: "approved" },
        { id: 4, amount: 250, status: "approved" }
    ];

    let approvedTotal = 0;

    for await (const transaction of asynchronousSource(transactions)) {
        if (
            transaction.status === "approved" &&
            Number.isFinite(transaction.amount) &&
            transaction.amount >= 0
        ) {
            approvedTotal += transaction.amount;
        }
    }

    console.log("Approved transaction total:", approvedTotal);

    assert.equal(approvedTotal, 1550);
}

function demonstrateMemoryAwareProcessing() {
    const values = createPipeline(function* () {
        yield* range(1, 1_000_001);
    });

    const result = values
        .filter(number => number % 3 === 0)
        .map(number => number * number)
        .take(5)
        .toArray();

    console.log("First five divisible-by-three squares:", result);
}

function demonstrateReduction() {
    const total = createPipeline(function* () {
        yield* range(1, 101);
    }).reduce((sum, value) => sum + value, 0);

    console.log("Total:", total);

    assert.equal(total, 5050);
}

function demonstrateErrorHandling() {
    try {
        const pipeline = createPipeline(function* () {
            yield* [10, 20, 30];
        }).map(value => {
            if (value === 20) {
                throw new PipelineError("Rejected value");
            }

            return value * 2;
        });

        console.log(pipeline.toArray());

    } catch (error) {
        console.error("Pipeline failure:", error.message);
    }

    try {
        [...range(1, 10, 0)];
    } catch (error) {
        console.error("Range validation:", error.message);
    }
}

function demonstrateFibonacci() {
    const sequence = [...fibonacci(12)];

    console.log("Fibonacci sequence:", sequence);

    assert.deepEqual(
        sequence.slice(0, 7),
        [0, 1, 1, 2, 3, 5, 8]
    );
}

function demonstrateEarlyTermination() {
    let processed = 0;

    function* source() {
        for (let value = 1; value <= 100; value++) {
            processed++;
            yield value;
        }
    }

    const iterator = source();

    const firstThree = [];

    for (const value of iterator) {
        firstThree.push(value);

        if (firstThree.length === 3) {
            break;
        }
    }

    console.log("Early termination:", firstThree);
    console.log("Values processed:", processed);

    assert.equal(processed, 3);
}

async function main() {
    console.log("\n1. LAZY PIPELINE");
    demonstrateLazyEvaluation();

    console.log("\n2. REUSABLE ITERATION");
    demonstrateIndependentIterations();

    console.log("\n3. INFINITE ITERATION");
    demonstrateInfiniteSources();

    console.log("\n4. ASYNCHRONOUS ITERATION");
    await processTransactions();

    console.log("\n5. MEMORY-AWARE PROCESSING");
    demonstrateMemoryAwareProcessing();

    console.log("\n6. REDUCTION");
    demonstrateReduction();

    console.log("\n7. ERROR HANDLING");
    demonstrateErrorHandling();

    console.log("\n8. FIBONACCI");
    demonstrateFibonacci();

    console.log("\n9. EARLY TERMINATION");
    demonstrateEarlyTermination();

    console.log("\nAll JavaScript demonstrations completed.");
}

main().catch(error => {
    console.error("Application failure:", error);
    process.exitCode = 1;
});
