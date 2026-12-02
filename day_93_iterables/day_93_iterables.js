"use strict";

const { performance } = require("node:perf_hooks");
const fs = require("node:fs");
const readline = require("node:readline");
const { Readable } = require("node:stream");

// ---------------------------------------------------------
// 1. ITERABLE AND ITERATOR FUNDAMENTALS
// ---------------------------------------------------------

function demonstrateFundamentals() {
    const numbers = [10, 20, 30, 40];
    const text = "JAVASCRIPT";
    const unique = new Set([1, 2, 3]);
    const mapping = new Map([
        ["language", "JavaScript"],
        ["runtime", "Node.js"]
    ]);

    console.log("\n--- Iterable Fundamentals ---");

    for (const number of numbers) {
        process.stdout.write(`${number} `);
    }

    console.log("\nString:", [...text]);
    console.log("Set:", [...unique]);
    console.log("Map:", [...mapping]);

    const iterator = numbers[Symbol.iterator]();

    console.log("First:", iterator.next());
    console.log("Second:", iterator.next());
}

// ---------------------------------------------------------
// 2. CUSTOM ITERABLE USING SYMBOL.ITERATOR
// ---------------------------------------------------------

class NumericRange {
    constructor(start, stop, step = 1) {
        if (![start, stop, step].every(Number.isSafeInteger)) {
            throw new TypeError("Range values must be safe integers.");
        }

        if (step === 0) {
            throw new RangeError("Step cannot be zero.");
        }

        if (step > 0 && start > stop) {
            throw new RangeError("Invalid positive range.");
        }

        if (step < 0 && start < stop) {
            throw new RangeError("Invalid negative range.");
        }

        this.start = start;
        this.stop = stop;
        this.step = step;
    }

    *[Symbol.iterator]() {
        if (this.step > 0) {
            for (let current = this.start; current < this.stop; current += this.step) {
                yield current;
            }
        } else {
            for (let current = this.start; current > this.stop; current += this.step) {
                yield current;
            }
        }
    }
}

// ---------------------------------------------------------
// 3. GENERATORS
// ---------------------------------------------------------

function* fibonacci(limit) {
    if (!Number.isSafeInteger(limit) || limit < 0) {
        throw new RangeError("Limit must be a nonnegative safe integer.");
    }

    let previous = 0;
    let current = 1;

    for (let i = 0; i < limit; i++) {
        yield previous;
        [previous, current] = [current, previous + current];
    }
}

function* batch(iterable, size) {
    if (!Number.isSafeInteger(size) || size <= 0) {
        throw new RangeError("Batch size must be positive.");
    }

    let current = [];

    for (const item of iterable) {
        current.push(item);

        if (current.length === size) {
            yield current;
            current = [];
        }
    }

    if (current.length > 0) {
        yield current;
    }
}

function* flatten(nested) {
    for (const group of nested) {
        for (const value of group) {
            yield value;
        }
    }
}

// ---------------------------------------------------------
// 4. ASYNCHRONOUS ITERABLE
// ---------------------------------------------------------

async function* asynchronousRange(start, stop, delay = 10) {
    if (![start, stop, delay].every(Number.isSafeInteger)) {
        throw new TypeError("Arguments must be safe integers.");
    }

    if (delay < 0 || start > stop) {
        throw new RangeError("Invalid asynchronous range.");
    }

    for (let current = start; current < stop; current++) {
        await new Promise(resolve => setTimeout(resolve, delay));
        yield current;
    }
}

async function consumeAsyncIterable(iterable) {
    const results = [];

    for await (const value of iterable) {
        results.push(value);
    }

    return results;
}

// ---------------------------------------------------------
// 5. ITERABLE PIPELINE
// ---------------------------------------------------------

class IterablePipeline {
    constructor(source) {
        if (source == null || typeof source[Symbol.iterator] !== "function") {
            throw new TypeError("A synchronous iterable is required.");
        }

        this.source = source;
    }

    map(callback) {
        if (typeof callback !== "function") {
            throw new TypeError("Map requires a function.");
        }

        const source = this.source;

        return new IterablePipeline((function* () {
            let index = 0;

            for (const item of source) {
                yield callback(item, index++);
            }
        })());
    }

    filter(predicate) {
        if (typeof predicate !== "function") {
            throw new TypeError("Filter requires a function.");
        }

        const source = this.source;

        return new IterablePipeline((function* () {
            let index = 0;

            for (const item of source) {
                if (predicate(item, index++)) {
                    yield item;
                }
            }
        })());
    }

    take(count) {
        if (!Number.isSafeInteger(count) || count < 0) {
            throw new RangeError("Count must be nonnegative.");
        }

        const source = this.source;

        return new IterablePipeline((function* () {
            let consumed = 0;

            for (const item of source) {
                if (consumed >= count) {
                    break;
                }

                yield item;
                consumed++;
            }
        })());
    }

    collect() {
        return Array.from(this.source);
    }

    reduce(callback, initialValue) {
        if (typeof callback !== "function") {
            throw new TypeError("Reduce requires a function.");
        }

        let accumulator = initialValue;
        let initialized = arguments.length >= 2;

        for (const item of this.source) {
            if (!initialized) {
                accumulator = item;
                initialized = true;
            } else {
                accumulator = callback(accumulator, item);
            }
        }

        if (!initialized) {
            throw new TypeError("Cannot reduce an empty iterable without an initial value.");
        }

        return accumulator;
    }
}

// ---------------------------------------------------------
// 6. ITERABLE VALIDATION
// ---------------------------------------------------------

function isIterable(value) {
    return value !== null &&
        value !== undefined &&
        typeof value[Symbol.iterator] === "function";
}

function isAsyncIterable(value) {
    return value !== null &&
        value !== undefined &&
        typeof value[Symbol.asyncIterator] === "function";
}

function requireIterable(value) {
    if (!isIterable(value)) {
        throw new TypeError("Value must implement Symbol.iterator.");
    }

    if (typeof value === "string") {
        throw new TypeError("Strings are not accepted as numeric collections.");
    }

    return value;
}

// ---------------------------------------------------------
// 7. STREAMING DATA PROCESSING
// ---------------------------------------------------------

function* validateRecords(records) {
    for (const record of records) {
        if (
            record === null ||
            typeof record !== "object" ||
            !Number.isSafeInteger(record.id) ||
            typeof record.value !== "number" ||
            !Number.isFinite(record.value)
        ) {
            continue;
        }

        yield Object.freeze({
            id: record.id,
            value: record.value,
            status: "validated"
        });
    }
}

function analyzeRecords(records) {
    let count = 0;
    let total = 0;
    let minimum = Infinity;
    let maximum = -Infinity;

    for (const record of records) {
        count++;
        total += record.value;
        minimum = Math.min(minimum, record.value);
        maximum = Math.max(maximum, record.value);
    }

    return Object.freeze({
        count,
        total,
        average: count === 0 ? 0 : total / count,
        minimum: count === 0 ? null : minimum,
        maximum: count === 0 ? null : maximum
    });
}

// ---------------------------------------------------------
// 8. ASYNCHRONOUS FILE ITERATION
// ---------------------------------------------------------

async function processLogFile(path) {
    const counts = new Map([
        ["INFO", 0],
        ["WARNING", 0],
        ["ERROR", 0]
    ]);

    try {
        const input = fs.createReadStream(path, {
            encoding: "utf8"
        });

        const lines = readline.createInterface({
            input,
            crlfDelay: Infinity
        });

        for await (const line of lines) {
            const level = line.trim().split(/\s+/, 1)[0].toUpperCase();

            if (counts.has(level)) {
                counts.set(level, counts.get(level) + 1);
            }
        }

        return Object.fromEntries(counts);
    } catch (error) {
        if (error.code === "ENOENT") {
            throw new Error(`Log file not found: ${path}`);
        }

        if (error.code === "EACCES") {
            throw new Error(`Permission denied: ${path}`);
        }

        throw error;
    }
}

// ---------------------------------------------------------
// 9. STREAMING EVENT PROCESSOR
// ---------------------------------------------------------

class EventProcessor {
    constructor() {
        this.handlers = new Map();
        this.processed = 0;
    }

    on(eventType, handler) {
        if (typeof eventType !== "string" || !eventType.trim()) {
            throw new TypeError("Event type is required.");
        }

        if (typeof handler !== "function") {
            throw new TypeError("Handler must be a function.");
        }

        if (!this.handlers.has(eventType)) {
            this.handlers.set(eventType, new Set());
        }

        this.handlers.get(eventType).add(handler);
    }

    async dispatch(event) {
        if (!event || typeof event.type !== "string") {
            throw new TypeError("Invalid event.");
        }

        const handlers = this.handlers.get(event.type) ?? new Set();

        for (const handler of handlers) {
            await handler(Object.freeze({ ...event }));
        }

        this.processed++;
    }

    async consume(iterable) {
        if (!isAsyncIterable(iterable)) {
            throw new TypeError("An asynchronous iterable is required.");
        }

        for await (const event of iterable) {
            await this.dispatch(event);
        }
    }
}

// ---------------------------------------------------------
// 10. ASYNC ITERABLE TRANSFORMATIONS
// ---------------------------------------------------------

async function* asyncMap(iterable, callback) {
    if (!isAsyncIterable(iterable)) {
        throw new TypeError("An asynchronous iterable is required.");
    }

    let index = 0;

    for await (const item of iterable) {
        yield await callback(item, index++);
    }
}

async function* asyncFilter(iterable, predicate) {
    if (!isAsyncIterable(iterable)) {
        throw new TypeError("An asynchronous iterable is required.");
    }

    let index = 0;

    for await (const item of iterable) {
        if (await predicate(item, index++)) {
            yield item;
        }
    }
}

// ---------------------------------------------------------
// 11. TESTS
// ---------------------------------------------------------

async function runTests() {
    const assert = require("node:assert/strict");

    assert.deepEqual([...new NumericRange(1, 6)], [1, 2, 3, 4, 5]);

    assert.deepEqual(
        [...new NumericRange(5, 0, -2)],
        [5, 3, 1]
    );

    assert.deepEqual([...fibonacci(7)], [0, 1, 1, 2, 3, 5, 8]);

    assert.deepEqual(
        [...batch([1, 2, 3, 4, 5], 2)],
        [[1, 2], [3, 4], [5]]
    );

    assert.deepEqual(
        [...flatten([[1, 2], [3], [4]])],
        [1, 2, 3, 4]
    );

    assert.deepEqual(
        new IterablePipeline([1, 2, 3, 4, 5])
            .filter(value => value % 2 === 0)
            .map(value => value * value)
            .collect(),
        [4, 16]
    );

    assert.equal(
        new IterablePipeline([1, 2, 3]).reduce((a, b) => a + b, 0),
        6
    );

    assert.deepEqual(
        [...validateRecords([
            { id: 1, value: 10 },
            { id: "invalid", value: 20 },
            { id: 2, value: 30 }
        ])].map(record => record.id),
        [1, 2]
    );

    assert.equal(isIterable([1, 2]), true);
    assert.equal(isIterable(10), false);

    await assert.rejects(
        async () => consumeAsyncIterable(10),
        TypeError
    );

    assert.deepEqual(
        await consumeAsyncIterable(asynchronousRange(1, 4, 0)),
        [1, 2, 3]
    );

    const mapped = await consumeAsyncIterable(
        asyncMap(asynchronousRange(1, 4, 0), async x => x * 2)
    );

    assert.deepEqual(mapped, [2, 4, 6]);

    console.log("\nAll JavaScript tests passed.");
}

// ---------------------------------------------------------
// 12. BENCHMARK
// ---------------------------------------------------------

function benchmark(size = 100000) {
    if (!Number.isSafeInteger(size) || size <= 0) {
        throw new RangeError("Size must be positive.");
    }

    let start = performance.now();

    const array = Array.from(
        { length: size },
        (_, index) => index * 2
    );

    const arrayDuration = performance.now() - start;

    start = performance.now();

    let total = 0;

    for (const value of (function* () {
        for (let i = 0; i < size; i++) {
            yield i * 2;
        }
    })()) {
        total += value;
    }

    const generatorDuration = performance.now() - start;

    console.log("\n--- Benchmark ---");
    console.log("Array duration:", arrayDuration.toFixed(3), "ms");
    console.log("Generator duration:", generatorDuration.toFixed(3), "ms");
    console.log("Array elements:", array.length);
    console.log("Generator total:", total);
}

// ---------------------------------------------------------
// 13. MAIN
// ---------------------------------------------------------

async function main() {
    demonstrateFundamentals();

    console.log("\n--- Custom Iterable ---");
    console.log([...new NumericRange(1, 11, 2)]);

    console.log("\n--- Generator ---");
    console.log([...fibonacci(10)]);

    console.log("\n--- Batch Processing ---");
    console.log([...batch([1, 2, 3, 4, 5, 6], 2)]);

    console.log("\n--- Pipeline ---");

    const pipeline = new IterablePipeline(
        new NumericRange(1, 21)
    )
        .filter(value => value % 2 === 0)
        .map(value => value ** 2)
        .take(5);

    console.log(pipeline.collect());

    console.log("\n--- Asynchronous Iterable ---");
    console.log(await consumeAsyncIterable(asynchronousRange(1, 6, 1)));

    console.log("\n--- Record Analysis ---");

    const records = [
        { id: 1, value: 100 },
        { id: 2, value: 200 },
        { id: 3, value: 300 }
    ];

    console.log(analyzeRecords(validateRecords(records)));

    console.log("\n--- Event Processing ---");

    const processor = new EventProcessor();

    processor.on("data", async event => {
        console.log("Processed event:", event.payload);
    });

    async function* events() {
        yield { type: "data", payload: "A" };
        yield { type: "data", payload: "B" };
    }

    await processor.consume(events());

    console.log("Processed count:", processor.processed);

    await runTests();
    benchmark();
}

main().catch(error => {
    console.error("Execution failed:", error.message);
    process.exitCode = 1;
});
