"use strict";

/*
 * ITERATORS IN JAVASCRIPT
 *
 * Covers:
 * - Iterable and iterator protocols
 * - Symbol.iterator
 * - Custom iterable classes
 * - Generator functions
 * - Lazy evaluation
 * - Iterator composition
 * - Stateful iteration
 * - Iterator helpers
 * - Infinite sequences
 * - Async iterators
 * - Async generators
 * - Event-driven processing
 * - Validation and failure handling
 * - Performance and resource management
 */

const assert = require("node:assert/strict");
const fs = require("node:fs");
const { performance } = require("node:perf_hooks");

// ============================================================
// 1. BASIC ITERABLES
// ============================================================

function demonstrateBasicIteration() {
    console.log("\n1. BASIC ITERATION");

    const values = [10, 20, 30, 40];

    const iterator = values[Symbol.iterator]();

    console.log(iterator.next());
    console.log(iterator.next());

    for (const value of values) {
        console.log(value);
    }

    console.log("Iterable:", typeof values[Symbol.iterator]);
}

// ============================================================
// 2. CUSTOM ITERATOR
// ============================================================

class NumericIterator {
    constructor(start, stop, step = 1) {
        if (![start, stop, step].every(Number.isSafeInteger)) {
            throw new TypeError("Bounds and step must be safe integers");
        }

        if (step === 0) {
            throw new RangeError("Step cannot be zero");
        }

        this.current = start;
        this.stop = stop;
        this.step = step;
    }

    next() {
        const finished = this.step > 0
            ? this.current >= this.stop
            : this.current <= this.stop;

        if (finished) {
            return { value: undefined, done: true };
        }

        const value = this.current;
        this.current += this.step;

        return { value, done: false };
    }

    [Symbol.iterator]() {
        return this;
    }
}

function demonstrateCustomIterator() {
    console.log("\n2. CUSTOM ITERATOR");

    console.log([...new NumericIterator(1, 6)]);
    console.log([...new NumericIterator(10, 0, -2)]);
}

// ============================================================
// 3. REUSABLE ITERABLE
// ============================================================

class NumericRange {
    constructor(start, stop) {
        this.start = start;
        this.stop = stop;
    }

    [Symbol.iterator]() {
        return new NumericIterator(this.start, this.stop);
    }
}

function demonstrateReusableIterable() {
    console.log("\n3. REUSABLE ITERABLE");

    const range = new NumericRange(1, 5);

    console.log([...range]);
    console.log([...range]);

    const first = range[Symbol.iterator]();
    const second = range[Symbol.iterator]();

    console.log(first.next());
    console.log(first.next());
    console.log(second.next());
}

// ============================================================
// 4. GENERATORS
// ============================================================

function* squareGenerator(limit) {
    if (!Number.isSafeInteger(limit) || limit < 0) {
        throw new RangeError("Limit must be a non-negative integer");
    }

    for (let number = 0; number < limit; number++) {
        yield number * number;
    }
}

function demonstrateGenerators() {
    console.log("\n4. GENERATORS");

    const squares = squareGenerator(6);

    console.log(squares.next());
    console.log(squares.next());
    console.log([...squares]);
}

// ============================================================
// 5. LAZY PIPELINES
// ============================================================

function* filterIterable(iterable, predicate) {
    if (typeof predicate !== "function") {
        throw new TypeError("Predicate must be a function");
    }

    for (const value of iterable) {
        if (predicate(value)) {
            yield value;
        }
    }
}

function* mapIterable(iterable, transform) {
    if (typeof transform !== "function") {
        throw new TypeError("Transform must be a function");
    }

    for (const value of iterable) {
        yield transform(value);
    }
}

function demonstrateLazyPipeline() {
    console.log("\n5. LAZY PIPELINE");

    const pipeline = mapIterable(
        filterIterable(
            new NumericRange(1, 11),
            value => value % 2 === 0
        ),
        value => value * value
    );

    console.log([...pipeline]);
}

// ============================================================
// 6. STATEFUL ITERATION
// ============================================================

class TransactionFeed {
    constructor(transactions, threshold) {
        if (!Array.isArray(transactions)) {
            throw new TypeError("Transactions must be an array");
        }

        if (!Number.isFinite(threshold)) {
            throw new TypeError("Threshold must be finite");
        }

        this.transactions = transactions;
        this.threshold = threshold;
    }

    *[Symbol.iterator]() {
        for (const transaction of this.transactions) {
            if (
                !Number.isSafeInteger(transaction.id) ||
                !Number.isFinite(transaction.amount)
            ) {
                throw new TypeError("Invalid transaction");
            }

            if (transaction.amount >= this.threshold) {
                yield Object.freeze({ ...transaction });
            }
        }
    }
}

function demonstrateTransactionFeed() {
    console.log("\n6. TRANSACTION FEED");

    const transactions = [
        { id: 101, amount: 250 },
        { id: 102, amount: 1500 },
        { id: 103, amount: 75 },
        { id: 104, amount: 3000 }
    ];

    for (const transaction of new TransactionFeed(transactions, 500)) {
        console.log(transaction);
    }
}

// ============================================================
// 7. MAP AND SET ITERATORS
// ============================================================

function demonstrateMapSet() {
    console.log("\n7. MAP AND SET ITERATION");

    const employees = new Map([
        [101, "Analyst"],
        [102, "Engineer"],
        [103, "Administrator"]
    ]);

    const uniqueDepartments = new Set([
        "Security",
        "Technology",
        "Security",
        "Research"
    ]);

    console.log("Map entries:", [...employees]);
    console.log("Map keys:", [...employees.keys()]);
    console.log("Map values:", [...employees.values()]);
    console.log("Unique departments:", [...uniqueDepartments]);
}

// ============================================================
// 8. INFINITE ITERATORS
// ============================================================

function* naturalNumbers() {
    let number = 1;

    while (true) {
        yield number++;
    }
}

function take(iterable, count) {
    if (!Number.isSafeInteger(count) || count < 0) {
        throw new RangeError("Count must be non-negative");
    }

    const iterator = iterable[Symbol.iterator]();
    const result = [];

    try {
        while (result.length < count) {
            const item = iterator.next();

            if (item.done) {
                break;
            }

            result.push(item.value);
        }
    } finally {
        if (typeof iterator.return === "function") {
            iterator.return();
        }
    }

    return result;
}

function demonstrateInfiniteIterator() {
    console.log("\n8. INFINITE ITERATOR");

    console.log(take(naturalNumbers(), 10));
}

// ============================================================
// 9. GENERATOR CONTROL
// ============================================================

function* configurableGenerator() {
    let multiplier = 1;

    while (true) {
        const received = yield multiplier;

        if (received !== undefined) {
            if (!Number.isSafeInteger(received)) {
                throw new TypeError("Multiplier must be an integer");
            }

            multiplier = received;
        }
    }
}

function demonstrateGeneratorControl() {
    console.log("\n9. GENERATOR CONTROL");

    const generator = configurableGenerator();

    console.log(generator.next());
    console.log(generator.next(5));
    console.log(generator.next(10));

    generator.return();
}

// ============================================================
// 10. ITERATOR COMPOSITION
// ============================================================

function* chain(...iterables) {
    for (const iterable of iterables) {
        yield* iterable;
    }
}

function* enumerate(iterable) {
    let index = 0;

    for (const value of iterable) {
        yield [index++, value];
    }
}

function demonstrateComposition() {
    console.log("\n10. ITERATOR COMPOSITION");

    console.log([...chain([1, 2], [3, 4], [5])]);

    console.log([...enumerate(["Python", "JavaScript", "C++"])]);
}

// ============================================================
// 11. VALIDATED ITERATOR
// ============================================================

function* validatedIterator(iterable, validator) {
    if (typeof validator !== "function") {
        throw new TypeError("Validator must be a function");
    }

    for (const value of iterable) {
        if (!validator(value)) {
            throw new RangeError(`Invalid value: ${value}`);
        }

        yield value;
    }
}

function demonstrateValidation() {
    console.log("\n11. VALIDATION");

    console.log([
        ...validatedIterator(
            [10, 20, 30],
            value => Number.isSafeInteger(value) && value > 0
        )
    ]);

    try {
        console.log([
            ...validatedIterator(
                [10, -5, 20],
                value => value > 0
            )
        ]);
    } catch (error) {
        console.log("Validation error:", error.message);
    }
}

// ============================================================
// 12. ASYNCHRONOUS ITERATOR
// ============================================================

class AsyncNumberRange {
    constructor(start, stop) {
        if (
            !Number.isSafeInteger(start) ||
            !Number.isSafeInteger(stop) ||
            start > stop
        ) {
            throw new RangeError("Invalid numeric range");
        }

        this.current = start;
        this.stop = stop;
    }

    [Symbol.asyncIterator]() {
        return {
            next: async () => {
                if (this.current >= this.stop) {
                    return { done: true, value: undefined };
                }

                const value = this.current++;

                await Promise.resolve();

                return { done: false, value };
            }
        };
    }
}

async function demonstrateAsyncIterator() {
    console.log("\n12. ASYNC ITERATOR");

    for await (const value of new AsyncNumberRange(1, 5)) {
        console.log(value);
    }
}

// ============================================================
// 13. ASYNC GENERATOR
// ============================================================

async function* asyncSensorFeed(readings) {
    for (const reading of readings) {
        if (!Number.isFinite(reading.temperature)) {
            throw new TypeError("Invalid sensor reading");
        }

        await Promise.resolve();

        yield reading;
    }
}

async function demonstrateAsyncGenerator() {
    console.log("\n13. ASYNC GENERATOR");

    const readings = [
        { id: "S01", temperature: 25 },
        { id: "S02", temperature: 42 },
        { id: "S03", temperature: 48 }
    ];

    for await (const reading of asyncSensorFeed(readings)) {
        if (reading.temperature >= 40) {
            console.log("ALERT:", reading);
        }
    }
}

// ============================================================
// 14. EVENT-DRIVEN ITERATION
// ============================================================

class EventQueue {
    constructor() {
        this.queue = [];
        this.waiters = [];
        this.closed = false;
    }

    push(value) {
        if (this.closed) {
            throw new Error("Queue is closed");
        }

        if (this.waiters.length > 0) {
            this.waiters.shift()({
                value,
                done: false
            });
        } else {
            this.queue.push(value);
        }
    }

    close() {
        if (this.closed) {
            return;
        }

        this.closed = true;

        while (this.waiters.length > 0) {
            this.waiters.shift()({
                value: undefined,
                done: true
            });
        }
    }

    [Symbol.asyncIterator]() {
        return this;
    }

    next() {
        if (this.queue.length > 0) {
            return Promise.resolve({
                value: this.queue.shift(),
                done: false
            });
        }

        if (this.closed) {
            return Promise.resolve({
                value: undefined,
                done: true
            });
        }

        return new Promise(resolve => {
            this.waiters.push(resolve);
        });
    }
}

async function demonstrateEventQueue() {
    console.log("\n14. EVENT-DRIVEN ITERATION");

    const queue = new EventQueue();

    queue.push("CONNECTED");
    queue.push("DATA_RECEIVED");
    queue.push("DISCONNECTED");

    queue.close();

    for await (const event of queue) {
        console.log("Event:", event);
    }
}

// ============================================================
// 15. FILE ITERATION
// ============================================================

function demonstrateFileIteration() {
    console.log("\n15. FILE ITERATION");

    const filename = "javascript_iterator_example.txt";

    fs.writeFileSync(
        filename,
        "Iterator protocol\nLazy evaluation\nGenerators\n",
        { encoding: "utf8", flag: "w" }
    );

    const lines = fs.readFileSync(filename, "utf8")
        .split(/\r?\n/)
        .filter(Boolean);

    for (const [index, line] of lines.entries()) {
        console.log(index + 1, line);
    }
}

// ============================================================
// 16. ITERATOR PERFORMANCE
// ============================================================

function demonstratePerformance() {
    console.log("\n16. PERFORMANCE");

    const started = performance.now();

    let total = 0;

    for (const value of new NumericRange(1, 100001)) {
        total += value;
    }

    const elapsed = performance.now() - started;

    console.log("Total:", total);
    console.log("Elapsed milliseconds:", elapsed.toFixed(3));
}

// ============================================================
// 17. TESTING
// ============================================================

function runTests() {
    console.log("\n17. TESTS");

    assert.deepEqual(
        [...new NumericRange(1, 5)],
        [1, 2, 3, 4]
    );

    assert.deepEqual(
        [...squareGenerator(4)],
        [0, 1, 4, 9]
    );

    assert.deepEqual(
        take(naturalNumbers(), 4),
        [1, 2, 3, 4]
    );

    assert.deepEqual(
        [...mapIterable(
            filterIterable([1, 2, 3, 4], x => x % 2 === 0),
            x => x * 10
        )],
        [20, 40]
    );

    assert.throws(
        () => new NumericIterator(1, 10, 0),
        RangeError
    );

    assert.throws(
        () => [...validatedIterator([1, -1], x => x > 0)],
        RangeError
    );

    console.log("All tests passed.");
}

// ============================================================
// 18. MAIN
// ============================================================

async function main() {
    demonstrateBasicIteration();
    demonstrateCustomIterator();
    demonstrateReusableIterable();
    demonstrateGenerators();
    demonstrateLazyPipeline();
    demonstrateTransactionFeed();
    demonstrateMapSet();
    demonstrateInfiniteIterator();
    demonstrateGeneratorControl();
    demonstrateComposition();
    demonstrateValidation();

    await demonstrateAsyncIterator();
    await demonstrateAsyncGenerator();
    await demonstrateEventQueue();

    demonstrateFileIteration();
    demonstratePerformance();

    runTests();
}

main().catch(error => {
    console.error("Execution failed:", error.message);
    process.exitCode = 1;
});
