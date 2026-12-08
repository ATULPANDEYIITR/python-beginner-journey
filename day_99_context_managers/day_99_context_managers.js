"use strict";

const { EventEmitter } = require("node:events");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const crypto = require("node:crypto");


class ResourceError extends Error {
    constructor(message) {
        super(message);
        this.name = "ResourceError";
    }
}

class TransactionError extends Error {
    constructor(message) {
        super(message);
        this.name = "TransactionError";
    }
}


// ============================================================
// 1. ASYNCHRONOUS RESOURCE LIFECYCLE
// ============================================================

class ManagedConnection {
    constructor(name, eventBus) {
        if (typeof name !== "string" || !name.trim()) {
            throw new TypeError("Connection name is required");
        }

        this.name = name;
        this.eventBus = eventBus;
        this.state = "NEW";
        this.operations = [];
    }

    async open() {
        if (this.state !== "NEW") {
            throw new ResourceError("Connection cannot be reopened");
        }

        await Promise.resolve();
        this.state = "OPEN";
        this.eventBus.emit("resource:opened", this.name);
    }

    async execute(operation) {
        if (this.state !== "OPEN") {
            throw new ResourceError("Connection is not open");
        }

        if (typeof operation !== "string" || !operation.trim()) {
            throw new TypeError("Invalid operation");
        }

        this.operations.push(operation);

        return {
            connection: this.name,
            operation,
            completed: true
        };
    }

    async close() {
        if (this.state === "CLOSED") {
            return;
        }

        this.state = "CLOSED";
        this.eventBus.emit("resource:closed", this.name);
    }
}


// ============================================================
// 2. ASYNC WITHRESOURCE CONTEXT MANAGER
// ============================================================

async function withResource(resource, callback) {
    if (
        !resource ||
        typeof resource.open !== "function" ||
        typeof resource.close !== "function"
    ) {
        throw new TypeError("Invalid managed resource");
    }

    if (typeof callback !== "function") {
        throw new TypeError("Callback must be a function");
    }

    let opened = false;

    try {
        await resource.open();
        opened = true;

        return await callback(resource);
    } finally {
        if (opened) {
            await resource.close();
        }
    }
}


// ============================================================
// 3. SYNCHRONOUS RESOURCE SCOPE
// ============================================================

function withFile(filePath, callback) {
    const descriptor = fs.openSync(filePath, "r");

    try {
        return callback(descriptor);
    } finally {
        fs.closeSync(descriptor);
    }
}


// ============================================================
// 4. TRANSACTION CONTEXT
// ============================================================

class Transaction {
    constructor(initialState = {}) {
        this.state = { ...initialState };
        this.snapshot = null;
        this.active = false;
        this.committed = false;
    }

    begin() {
        if (this.active) {
            throw new TransactionError("Transaction already active");
        }

        this.snapshot = structuredClone(this.state);
        this.active = true;
    }

    set(key, value) {
        if (!this.active) {
            throw new TransactionError("Transaction is inactive");
        }

        if (typeof key !== "string" || !key.trim()) {
            throw new TypeError("Invalid state key");
        }

        this.state[key] = value;
    }

    delete(key) {
        if (!this.active) {
            throw new TransactionError("Transaction is inactive");
        }

        delete this.state[key];
    }

    commit() {
        if (!this.active) {
            throw new TransactionError("Transaction is inactive");
        }

        this.committed = true;
        this.active = false;
        this.snapshot = null;
    }

    rollback() {
        if (!this.active) {
            return;
        }

        this.state = this.snapshot;
        this.snapshot = null;
        this.active = false;
        this.committed = false;
    }
}

async function withTransaction(transaction, callback) {
    transaction.begin();

    try {
        const result = await callback(transaction);
        transaction.commit();
        return result;
    } catch (error) {
        transaction.rollback();
        throw error;
    }
}


// ============================================================
// 5. EVENT-DRIVEN RESOURCE MONITORING
// ============================================================

class ResourceMonitor extends EventEmitter {
    constructor() {
        super();
        this.resources = new Map();

        this.on("resource:opened", name => {
            this.resources.set(name, {
                state: "OPEN",
                openedAt: Date.now()
            });
        });

        this.on("resource:closed", name => {
            const resource = this.resources.get(name);

            if (resource) {
                resource.state = "CLOSED";
                resource.closedAt = Date.now();
            }
        });
    }

    activeResources() {
        return [...this.resources.entries()]
            .filter(([, resource]) => resource.state === "OPEN")
            .map(([name]) => name);
    }
}


// ============================================================
// 6. POLICY-BASED EXECUTION SCOPE
// ============================================================

class ExecutionScope {
    constructor(options = {}) {
        this.timeoutMs = options.timeoutMs ?? 5000;
        this.allowedOperations = new Set(
            options.allowedOperations ?? []
        );

        if (!Number.isFinite(this.timeoutMs) || this.timeoutMs <= 0) {
            throw new RangeError("Timeout must be positive");
        }

        this.startedAt = null;
        this.active = false;
    }

    async enter() {
        if (this.active) {
            throw new ResourceError("Scope is already active");
        }

        this.startedAt = performance.now();
        this.active = true;
    }

    authorize(operation) {
        if (!this.active) {
            throw new ResourceError("Execution scope is inactive");
        }

        if (!this.allowedOperations.has(operation)) {
            throw new ResourceError(`Operation denied: ${operation}`);
        }

        if (performance.now() - this.startedAt > this.timeoutMs) {
            throw new ResourceError("Execution timeout exceeded");
        }
    }

    async exit() {
        this.active = false;
        this.startedAt = null;
    }
}

async function withExecutionScope(scope, callback) {
    await scope.enter();

    try {
        return await callback(scope);
    } finally {
        await scope.exit();
    }
}


// ============================================================
// 7. MULTIPLE RESOURCE MANAGEMENT
// ============================================================

async function withResources(resources, callback) {
    const opened = [];

    try {
        for (const resource of resources) {
            await resource.open();
            opened.push(resource);
        }

        return await callback(opened);
    } finally {
        const errors = [];

        // Reverse-order cleanup mirrors stack-based resource management.
        for (const resource of opened.reverse()) {
            try {
                await resource.close();
            } catch (error) {
                errors.push(error);
            }
        }

        if (errors.length > 0) {
            throw new AggregateError(errors, "Resource cleanup failed");
        }
    }
}


// ============================================================
// 8. TEMPORARY FILE MANAGEMENT
// ============================================================

async function withTemporaryFile(callback) {
    const directory = fs.mkdtempSync(
        path.join(os.tmpdir(), "context-scope-")
    );

    const filePath = path.join(directory, "report.txt");

    try {
        fs.writeFileSync(filePath, "Execution completed", {
            encoding: "utf8",
            flag: "wx",
            mode: 0o600
        });

        return await callback(filePath);
    } finally {
        fs.rmSync(directory, {
            recursive: true,
            force: true
        });
    }
}


// ============================================================
// 9. IDEMPOTENT DISPOSAL AND ASYNC ITERATION
// ============================================================

class AsyncResource {
    constructor() {
        this.disposed = false;
        this.counter = 0;
    }

    async [Symbol.asyncDispose]() {
        if (this.disposed) {
            return;
        }

        this.disposed = true;
    }

    async next() {
        if (this.disposed) {
            throw new ResourceError("Resource disposed");
        }

        if (this.counter >= 3) {
            return { done: true };
        }

        return {
            done: false,
            value: ++this.counter
        };
    }

    [Symbol.asyncIterator]() {
        return this;
    }
}


// ============================================================
// 10. DEMONSTRATIONS AND TESTS
// ============================================================

function assert(condition, message) {
    if (!condition) {
        throw new Error(`Assertion failed: ${message}`);
    }
}

async function testResourceLifecycle() {
    const monitor = new ResourceMonitor();
    const connection = new ManagedConnection("database", monitor);

    const result = await withResource(connection, async resource => {
        assert(resource.state === "OPEN", "Resource should be open");
        return resource.execute("SELECT 1");
    });

    assert(result.completed, "Operation should complete");
    assert(connection.state === "CLOSED", "Resource should close");
    assert(monitor.activeResources().length === 0, "No active resources");
}

async function testTransactionCommit() {
    const transaction = new Transaction({ balance: 1000 });

    await withTransaction(transaction, async tx => {
        tx.set("balance", 750);
    });

    assert(transaction.state.balance === 750, "Commit failed");
    assert(transaction.committed, "Commit flag missing");
}

async function testTransactionRollback() {
    const transaction = new Transaction({ balance: 1000 });

    try {
        await withTransaction(transaction, async tx => {
            tx.set("balance", 0);
            throw new Error("Payment failed");
        });
    } catch (error) {
        assert(error.message === "Payment failed", "Unexpected error");
    }

    assert(transaction.state.balance === 1000, "Rollback failed");
}

async function testExecutionPolicy() {
    const scope = new ExecutionScope({
        timeoutMs: 1000,
        allowedOperations: ["READ", "WRITE"]
    });

    await withExecutionScope(scope, async policy => {
        policy.authorize("READ");

        let rejected = false;

        try {
            policy.authorize("DELETE");
        } catch (error) {
            rejected = true;
        }

        assert(rejected, "Unauthorized operation was accepted");
    });

    assert(!scope.active, "Scope was not released");
}

async function testMultipleResources() {
    const monitor = new ResourceMonitor();

    const resources = [
        new ManagedConnection("database", monitor),
        new ManagedConnection("cache", monitor),
        new ManagedConnection("storage", monitor)
    ];

    const results = await withResources(resources, async opened => {
        return Promise.all(
            opened.map(resource => resource.execute("health_check"))
        );
    });

    assert(results.length === 3, "Incorrect result count");
    assert(
        resources.every(resource => resource.state === "CLOSED"),
        "Not all resources were released"
    );
}

async function testTemporaryFile() {
    const content = await withTemporaryFile(async filePath => {
        return fs.readFileSync(filePath, "utf8");
    });

    assert(content === "Execution completed", "File contents differ");
}

async function testFileScope() {
    const filePath = path.join(
        os.tmpdir(),
        `context-${crypto.randomUUID()}.txt`
    );

    fs.writeFileSync(filePath, "safe content");

    try {
        const content = withFile(filePath, descriptor => {
            return fs.readFileSync(descriptor, "utf8");
        });

        assert(content === "safe content", "File read failed");
    } finally {
        fs.unlinkSync(filePath);
    }
}

async function testAsyncIteration() {
    const resource = new AsyncResource();
    const values = [];

    try {
        for await (const value of resource) {
            values.push(value);
        }
    } finally {
        await resource[Symbol.asyncDispose]();
    }

    assert(values.join(",") === "1,2,3", "Iteration failed");
    assert(resource.disposed, "Async disposal failed");
}

async function main() {
    const tests = [
        testResourceLifecycle,
        testTransactionCommit,
        testTransactionRollback,
        testExecutionPolicy,
        testMultipleResources,
        testTemporaryFile,
        testFileScope,
        testAsyncIteration
    ];

    let passed = 0;

    for (const test of tests) {
        try {
            await test();
            passed++;
            process.stdout.write(`PASS: ${test.name}\n`);
        } catch (error) {
            process.stderr.write(
                `FAIL: ${test.name}: ${error.stack}\n`
            );
            process.exitCode = 1;
            throw error;
        }
    }

    console.log(`\nCompleted: ${passed}/${tests.length} tests passed`);
}

main().catch(error => {
    console.error("Execution terminated:", error.message);
    process.exitCode = 1;
});
