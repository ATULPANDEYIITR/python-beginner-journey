"use strict";

/*
 * SPECIAL METHODS IN JAVASCRIPT
 *
 * Demonstrates:
 * - Well-known symbols
 * - Symbol.iterator and Symbol.asyncIterator
 * - Symbol.toPrimitive
 * - Symbol.toStringTag
 * - Symbol.hasInstance
 * - Symbol.dispose
 * - Custom coercion and comparison
 * - Proxy-based property interception
 * - Event-driven policy evaluation
 * - Asynchronous processing
 * - Validation and error handling
 */

const assert = require("node:assert/strict");
const { EventEmitter } = require("node:events");

class DomainError extends Error {
    constructor(message) {
        super(message);
        this.name = "DomainError";
    }
}

class CurrencyAmount {
    #minorUnits;
    #currency;

    constructor(amount, currency = "INR") {
        if (!Number.isFinite(amount)) {
            throw new TypeError("Amount must be finite.");
        }

        if (!/^[A-Z]{3}$/.test(currency)) {
            throw new TypeError("Invalid currency code.");
        }

        this.#minorUnits = Math.round(amount * 100);
        this.#currency = currency;
        Object.freeze(this);
    }

    get amount() {
        return this.#minorUnits / 100;
    }

    get currency() {
        return this.#currency;
    }

    add(other) {
        this.#check(other);
        return new CurrencyAmount(
            this.amount + other.amount,
            this.#currency
        );
    }

    subtract(other) {
        this.#check(other);
        return new CurrencyAmount(
            this.amount - other.amount,
            this.#currency
        );
    }

    multiply(factor) {
        if (!Number.isFinite(factor)) {
            throw new TypeError("Multiplier must be finite.");
        }

        return new CurrencyAmount(
            this.amount * factor,
            this.#currency
        );
    }

    equals(other) {
        return other instanceof CurrencyAmount &&
            this.#minorUnits === other.#minorUnits &&
            this.#currency === other.#currency;
    }

    #check(other) {
        if (!(other instanceof CurrencyAmount)) {
            throw new TypeError("Expected CurrencyAmount.");
        }

        if (other.#currency !== this.#currency) {
            throw new DomainError("Currency mismatch.");
        }
    }

    [Symbol.toPrimitive](hint) {
        if (hint === "string") {
            return `${this.#currency} ${this.amount.toFixed(2)}`;
        }

        if (hint === "number") {
            return this.amount;
        }

        return `${this.#currency}:${this.amount.toFixed(2)}`;
    }

    get [Symbol.toStringTag]() {
        return "CurrencyAmount";
    }

    toJSON() {
        return {
            amount: this.amount,
            currency: this.#currency
        };
    }
}

class Inventory {
    #items = new Map();

    constructor(entries = []) {
        for (const [name, quantity] of entries) {
            this.set(name, quantity);
        }
    }

    set(name, quantity) {
        if (typeof name !== "string" || !name.trim()) {
            throw new TypeError("Invalid item name.");
        }

        if (!Number.isSafeInteger(quantity) || quantity < 0) {
            throw new RangeError("Invalid inventory quantity.");
        }

        this.#items.set(name, quantity);
        return this;
    }

    get(name) {
        return this.#items.get(name);
    }

    has(name) {
        return this.#items.has(name);
    }

    get size() {
        return this.#items.size;
    }

    get totalUnits() {
        let total = 0;

        for (const quantity of this.#items.values()) {
            total += quantity;
        }

        return total;
    }

    merge(other) {
        if (!(other instanceof Inventory)) {
            throw new TypeError("Expected Inventory.");
        }

        const result = new Inventory(this.#items);

        for (const [name, quantity] of other) {
            result.set(
                name,
                (result.get(name) || 0) + quantity
            );
        }

        return result;
    }

    *[Symbol.iterator]() {
        for (const entry of this.#items.entries()) {
            yield Object.freeze([...entry]);
        }
    }

    [Symbol.toPrimitive](hint) {
        if (hint === "string") {
            return `Inventory(${this.totalUnits} units)`;
        }

        return this.totalUnits;
    }
}

class AsyncBatch {
    constructor(values, delay = 0) {
        if (!Array.isArray(values)) {
            throw new TypeError("Expected an array.");
        }

        if (!Number.isFinite(delay) || delay < 0) {
            throw new RangeError("Invalid delay.");
        }

        this.values = [...values];
        this.delay = delay;
    }

    async *[Symbol.asyncIterator]() {
        for (const value of this.values) {
            if (this.delay > 0) {
                await new Promise(resolve =>
                    setTimeout(resolve, this.delay)
                );
            }

            yield value;
        }
    }
}

class RepositoryPolicy {
    static [Symbol.hasInstance](instance) {
        return Boolean(
            instance &&
            instance.policyType === "repository"
        );
    }

    constructor() {
        this.policyType = "repository";
    }
}

class PolicyEngine extends EventEmitter {
    #rules;
    #history = [];

    constructor(rules) {
        super();

        if (!Array.isArray(rules)) {
            throw new TypeError("Rules must be an array.");
        }

        this.#rules = rules.map(rule => {
            if (
                typeof rule.name !== "string" ||
                typeof rule.evaluate !== "function"
            ) {
                throw new TypeError("Invalid policy rule.");
            }

            return Object.freeze({ ...rule });
        });
    }

    get history() {
        return this.#history.map(item => ({ ...item }));
    }

    evaluate(context) {
        const results = [];

        for (const rule of this.#rules) {
            let passed;

            try {
                passed = rule.evaluate(context) === true;
            } catch (error) {
                passed = false;

                results.push({
                    rule: rule.name,
                    passed: false,
                    error: error.message
                });

                continue;
            }

            results.push({
                rule: rule.name,
                passed
            });
        }

        const decision = Object.freeze({
            allowed: results.every(result => result.passed),
            results,
            timestamp: new Date().toISOString()
        });

        this.#history.push(decision);
        this.emit("evaluated", decision);

        return decision;
    }
}

class Resource {
    constructor(name) {
        this.name = name;
        this.disposed = false;
    }

    use() {
        if (this.disposed) {
            throw new DomainError("Resource is disposed.");
        }

        return `Using ${this.name}`;
    }

    [Symbol.dispose]() {
        this.disposed = true;
    }
}

function createValidatedRecord(initial = {}) {
    const data = Object.create(null);

    for (const [key, value] of Object.entries(initial)) {
        if (!/^[a-zA-Z][a-zA-Z0-9_]*$/.test(key)) {
            throw new TypeError("Invalid property name.");
        }

        data[key] = value;
    }

    return new Proxy(data, {
        get(target, property, receiver) {
            if (typeof property === "symbol") {
                return Reflect.get(target, property, receiver);
            }

            if (!Object.hasOwn(target, property)) {
                throw new ReferenceError(
                    `Unknown property: ${property}`
                );
            }

            return Reflect.get(target, property, receiver);
        },

        set(target, property, value) {
            if (
                typeof property !== "string" ||
                !/^[a-zA-Z][a-zA-Z0-9_]*$/.test(property)
            ) {
                throw new TypeError("Invalid property.");
            }

            if (property === "status" &&
                !["active", "inactive", "pending"].includes(value)) {
                throw new DomainError("Invalid status.");
            }

            target[property] = value;
            return true;
        },

        deleteProperty(target, property) {
            if (property === "id") {
                throw new DomainError("ID cannot be deleted.");
            }

            return Reflect.deleteProperty(target, property);
        }
    });
}

async function processBatch(batch, handler) {
    if (typeof handler !== "function") {
        throw new TypeError("Handler must be a function.");
    }

    const results = [];

    for await (const item of batch) {
        results.push(await handler(item));
    }

    return results;
}

async function main() {
    console.log("SPECIAL METHODS IN JAVASCRIPT");

    const first = new CurrencyAmount(1500);
    const second = new CurrencyAmount(500);

    assert.equal(first.add(second).amount, 2000);
    assert.equal(first.subtract(second).amount, 1000);
    assert.equal(first.multiply(2).amount, 3000);
    assert.equal(first.equals(new CurrencyAmount(1500)), true);

    console.log("String conversion:", String(first));
    console.log("Numeric conversion:", Number(first));
    console.log("Type tag:", Object.prototype.toString.call(first));
    console.log("JSON:", JSON.stringify(first));

    const inventoryA = new Inventory([
        ["Laptop", 5],
        ["Mouse", 10]
    ]);

    const inventoryB = new Inventory([
        ["Laptop", 2],
        ["Keyboard", 4]
    ]);

    const merged = inventoryA.merge(inventoryB);

    assert.equal(merged.get("Laptop"), 7);
    assert.equal(merged.totalUnits, 21);

    console.log("Inventory:", String(merged));

    for (const [name, quantity] of merged) {
        console.log(`${name}: ${quantity}`);
    }

    const batch = new AsyncBatch([10, 20, 30]);

    const processed = await processBatch(
        batch,
        async value => value * 2
    );

    assert.deepEqual(processed, [20, 40, 60]);
    console.log("Async iteration:", processed);

    const policy = new RepositoryPolicy();
    assert.equal(policy instanceof RepositoryPolicy, true);

    const engine = new PolicyEngine([
        {
            name: "reviews",
            evaluate: context => context.approvals >= 2
        },
        {
            name: "checks",
            evaluate: context => context.checksPassed === true
        },
        {
            name: "conversations",
            evaluate: context => context.unresolved === 0
        }
    ]);

    engine.on("evaluated", result => {
        console.log("Policy event:", result.allowed);
    });

    const decision = engine.evaluate({
        approvals: 2,
        checksPassed: true,
        unresolved: 0
    });

    assert.equal(decision.allowed, true);

    const record = createValidatedRecord({
        id: 101,
        status: "pending"
    });

    record.status = "active";

    assert.equal(record.status, "active");

    try {
        record.status = "unknown";
    } catch (error) {
        console.log("Expected validation error:", error.message);
    }

    const resource = new Resource("Database connection");
    assert.equal(resource.use(), "Using Database connection");

    resource[Symbol.dispose]();

    assert.throws(() => resource.use(), DomainError);

    assert.throws(
        () => first.add(new CurrencyAmount(100, "USD")),
        DomainError
    );

    console.log("All JavaScript special-method tests passed.");
}

main().catch(error => {
    console.error("Execution failed:", error.message);
    process.exitCode = 1;
});
