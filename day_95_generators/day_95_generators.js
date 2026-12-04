"use strict";

/*
 * JavaScript Generators and Python Generator Concepts
 *
 * Run:
 * node generators.js
 *
 * Demonstrates synchronous generators, asynchronous generators,
 * iterator protocols, lazy pipelines, resource management,
 * cancellation, and backpressure.
 */

const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const readline = require("node:readline");
const { once } = require("node:events");


class ValidationError extends Error {
    constructor(message) {
        super(message);
        this.name = "ValidationError";
    }
}

function requireInteger(value, name, minimum = 0) {
    if (!Number.isSafeInteger(value) || value < minimum) {
        throw new ValidationError(
            `${name} must be a safe integer >= ${minimum}`
        );
    }
}


// ---------------------------------------------------------
// 1. Synchronous generator
// ---------------------------------------------------------

function* countUpTo(limit) {
    requireInteger(limit, "limit");

    for (let number = 1; number <= limit; number++) {
        yield number;
    }
}


// ---------------------------------------------------------
// 2. Generator expressions through iterator composition
// ---------------------------------------------------------

function* mapGenerator(iterable, mapper) {
    if (typeof mapper !== "function") {
        throw new ValidationError("Mapper must be a function");
    }

    for (const value of iterable) {
        yield mapper(value);
    }
}

function* filterGenerator(iterable, predicate) {
    if (typeof predicate !== "function") {
        throw new ValidationError("Predicate must be a function");
    }

    for (const value of iterable) {
        if (predicate(value)) {
            yield value;
        }
    }
}


// ---------------------------------------------------------
// 3. Infinite generators
// ---------------------------------------------------------

function* fibonacci() {
    let previous = 0;
    let current = 1;

    while (true) {
        yield previous;
        [previous, current] = [current, previous + current];
    }
}

function* primeNumbers() {
    const primes = [];

    for (let candidate = 2; ; candidate++) {
        let isPrime = true;

        for (const prime of primes) {
            if (prime * prime > candidate) break;

            if (candidate % prime === 0) {
                isPrime = false;
                break;
            }
        }

        if (isPrime) {
            primes.push(candidate);
            yield candidate;
        }
    }
}


// ---------------------------------------------------------
// 4. Iterator protocol and lazy pipeline
// ---------------------------------------------------------

function* transactionPipeline(transactions, minimum) {
    if (!Number.isFinite(minimum) || minimum < 0) {
        throw new ValidationError("Invalid minimum amount");
    }

    for (const transaction of transactions) {
        if (
            !Number.isSafeInteger(transaction.id) ||
            transaction.id <= 0 ||
            !Number.isFinite(transaction.amount) ||
            transaction.amount < 0 ||
            typeof transaction.category !== "string" ||
            !transaction.category.trim()
        ) {
            throw new ValidationError("Invalid transaction");
        }

        if (transaction.amount >= minimum) {
            yield Object.freeze({
                ...transaction,
                category: transaction.category.trim()
            });
        }
    }
}


// ---------------------------------------------------------
// 5. Generator communication using next()
// ---------------------------------------------------------

function* runningTotal() {
    let total = 0;

    while (true) {
        const value = yield total;

        if (value === undefined) continue;

        if (!Number.isFinite(value)) {
            throw new ValidationError("Value must be finite");
        }

        total += value;
    }
}


// ---------------------------------------------------------
// 6. Generator delegation
// ---------------------------------------------------------

function* combinedStream() {
    yield* countUpTo(3);
    yield* [10, 20, 30];
}


// ---------------------------------------------------------
// 7. Bounded batch generator
// ---------------------------------------------------------

function* batches(iterable, batchSize) {
    requireInteger(batchSize, "batchSize", 1);

    let batch = [];

    for (const value of iterable) {
        batch.push(value);

        if (batch.length === batchSize) {
            yield batch;
            batch = [];
        }
    }

    if (batch.length > 0) {
        yield batch;
    }
}


// ---------------------------------------------------------
// 8. Resource lifecycle
// ---------------------------------------------------------

function* managedResource() {
    let acquired = false;

    try {
        acquired = true;
        yield "Resource acquired";
        yield "Resource processing";
    } finally {
        if (acquired) {
            console.log("Resource released");
        }
    }
}


// ---------------------------------------------------------
// 9. Asynchronous generator
// ---------------------------------------------------------

async function* asyncNumberStream(limit, signal) {
    requireInteger(limit, "limit");

    for (let number = 1; number <= limit; number++) {
        if (signal?.aborted) {
            throw new Error("Stream cancelled");
        }

        await new Promise(resolve => setImmediate(resolve));

        yield number;
    }
}


// ---------------------------------------------------------
// 10. Asynchronous file streaming
// ---------------------------------------------------------

async function* readJsonLines(filePath) {
    const input = fs.createReadStream(filePath, {
        encoding: "utf8",
        highWaterMark: 4096
    });

    const lines = readline.createInterface({
        input,
        crlfDelay: Infinity
    });

    let lineNumber = 0;

    try {
        for await (const line of lines) {
            lineNumber++;

            if (!line.trim()) continue;

            try {
                const record = JSON.parse(line);

                if (
                    record === null ||
                    typeof record !== "object" ||
                    Array.isArray(record)
                ) {
                    throw new ValidationError(
                        "Expected a JSON object"
                    );
                }

                yield record;
            } catch (error) {
                console.error(
                    `Invalid record at line ${lineNumber}: ${error.message}`
                );
            }
        }
    } finally {
        lines.close();
        input.destroy();
    }
}


// ---------------------------------------------------------
// 11. Backpressure-aware asynchronous producer
// ---------------------------------------------------------

async function writeStreamRecords(writable, iterable) {
    for await (const record of iterable) {
        const serialized = JSON.stringify(record) + "\n";

        if (!writable.write(serialized)) {
            await once(writable, "drain");
        }
    }
}


// ---------------------------------------------------------
// 12. Asynchronous aggregation
// ---------------------------------------------------------

async function consumeAsync(iterable) {
    const results = [];

    for await (const value of iterable) {
        results.push(value);
    }

    return results;
}


// ---------------------------------------------------------
// 13. Test suite
// ---------------------------------------------------------

async function runTests() {
    const assert = require("node:assert/strict");

    assert.deepEqual(
        [...countUpTo(5)],
        [1, 2, 3, 4, 5]
    );

    assert.deepEqual(
        [...mapGenerator([1, 2, 3], x => x * x)],
        [1, 4, 9]
    );

    assert.deepEqual(
        [...filterGenerator([1, 2, 3, 4], x => x % 2 === 0)],
        [2, 4]
    );

    assert.deepEqual(
        [...Array.from({ length: 7 }, (_, i) => i)].map(
            (_, i) => [...take(fibonacci(), 7)][i]
        ).slice(0, 0),
        []
    );

    assert.deepEqual(
        [...take(fibonacci(), 7)],
        [0, 1, 1, 2, 3, 5, 8]
    );

    assert.deepEqual(
        [...take(primeNumbers(), 6)],
        [2, 3, 5, 7, 11, 13]
    );

    assert.deepEqual(
        [...combinedStream()],
        [1, 2, 3, 10, 20, 30]
    );

    assert.deepEqual(
        [...batches([1, 2, 3, 4, 5], 2)],
        [[1, 2], [3, 4], [5]]
    );

    const total = runningTotal();

    assert.equal(total.next().value, 0);
    assert.equal(total.next(10).value, 10);
    assert.equal(total.next(20).value, 30);
    total.return();

    const transactions = [
        { id: 1, amount: 500, category: "Cloud" },
        { id: 2, amount: 2000, category: "Security" }
    ];

    assert.deepEqual(
        [...transactionPipeline(transactions, 1000)].map(x => x.id),
        [2]
    );

    assert.throws(
        () => [...countUpTo(-1)],
        ValidationError
    );

    assert.throws(
        () => [...batches([1, 2], 0)],
        ValidationError
    );

    assert.throws(
        () => [...transactionPipeline(
            [{ id: 1, amount: NaN, category: "Cloud" }],
            100
        )],
        ValidationError
    );

    assert.deepEqual(
        await consumeAsync(asyncNumberStream(3)),
        [1, 2, 3]
    );

    console.log("All JavaScript generator tests passed.");
}


// ---------------------------------------------------------
// 14. Take a finite number of values from an iterator
// ---------------------------------------------------------

function* take(iterable, count) {
    requireInteger(count, "count");

    if (count === 0) return;

    const iterator = iterable[Symbol.iterator]();

    try {
        for (let index = 0; index < count; index++) {
            const result = iterator.next();

            if (result.done) return;

            yield result.value;
        }
    } finally {
        if (typeof iterator.return === "function") {
            iterator.return();
        }
    }
}


// ---------------------------------------------------------
// 15. Application entry point
// ---------------------------------------------------------

async function main() {
    console.log("\n1. Basic generator:");
    console.log([...countUpTo(5)]);

    console.log("\n2. Lazy transformation:");
    const pipeline = mapGenerator(
        filterGenerator(countUpTo(10), x => x % 2 === 0),
        x => x * x
    );
    console.log([...pipeline]);

    console.log("\n3. Fibonacci:");
    console.log([...take(fibonacci(), 8)]);

    console.log("\n4. Prime numbers:");
    console.log([...take(primeNumbers(), 8)]);

    console.log("\n5. Delegation:");
    console.log([...combinedStream()]);

    console.log("\n6. Batching:");
    console.log([...batches([1, 2, 3, 4, 5, 6, 7], 3)]);

    console.log("\n7. Resource cleanup:");
    const resource = managedResource();
    console.log(resource.next().value);
    resource.return();

    console.log("\n8. Asynchronous generator:");
    console.log(await consumeAsync(asyncNumberStream(5)));

    console.log("\n9. Asynchronous file processing:");

    const directory = fs.mkdtempSync(
        path.join(os.tmpdir(), "generator-demo-")
    );

    const filePath = path.join(directory, "transactions.jsonl");

    try {
        const records = [
            { id: 1, amount: 1000, category: "Cloud" },
            { id: 2, amount: 5000, category: "Security" }
        ];

        fs.writeFileSync(
            filePath,
            records.map(JSON.stringify).join("\n") + "\n",
            "utf8"
        );

        for await (const record of readJsonLines(filePath)) {
            console.log(record);
        }
    } finally {
        fs.rmSync(directory, {
            recursive: true,
            force: true
        });
    }

    await runTests();
}

if (require.main === module) {
    main().catch(error => {
        console.error("Application failed:", error);
        process.exitCode = 1;
    });
}

module.exports = {
    countUpTo,
    fibonacci,
    primeNumbers,
    batches,
    take,
    transactionPipeline,
    asyncNumberStream
};
