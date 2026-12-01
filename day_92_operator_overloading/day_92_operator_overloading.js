"use strict";

/*
 * Operator Overloading: JavaScript Perspective
 *
 * JavaScript does not support user-defined operator overloading.
 * This implementation uses immutable domain objects, explicit
 * arithmetic methods, validation, asynchronous processing,
 * and an event-driven calculation engine.
 */

const { EventEmitter } = require("node:events");

class DomainError extends Error {
    constructor(message) {
        super(message);
        this.name = "DomainError";
    }
}

class CurrencyError extends DomainError {
    constructor(message) {
        super(message);
        this.name = "CurrencyError";
    }
}

class DimensionError extends DomainError {
    constructor(message) {
        super(message);
        this.name = "DimensionError";
    }
}

function validateNumber(value, name = "value") {
    if (typeof value !== "number" || !Number.isFinite(value)) {
        throw new TypeError(`${name} must be a finite number.`);
    }
    return value;
}

class Money {
    #amount;
    #currency;

    constructor(amount, currency = "INR") {
        if (typeof amount !== "number" && typeof amount !== "bigint") {
            throw new TypeError("Amount must be a number or bigint.");
        }

        if (typeof amount === "number" && !Number.isFinite(amount)) {
            throw new TypeError("Amount must be finite.");
        }

        if (typeof currency !== "string" || !/^[A-Z]{3}$/.test(currency)) {
            throw new TypeError("Currency must be a three-letter uppercase code.");
        }

        this.#amount = amount;
        this.#currency = currency;

        Object.freeze(this);
    }

    get amount() {
        return this.#amount;
    }

    get currency() {
        return this.#currency;
    }

    #assertCompatible(other) {
        if (!(other instanceof Money)) {
            throw new TypeError("Expected Money object.");
        }

        if (this.currency !== other.currency) {
            throw new CurrencyError("Currency mismatch.");
        }
    }

    add(other) {
        this.#assertCompatible(other);
        return new Money(this.amount + other.amount, this.currency);
    }

    subtract(other) {
        this.#assertCompatible(other);
        return new Money(this.amount - other.amount, this.currency);
    }

    multiply(factor) {
        validateNumber(factor, "factor");
        return new Money(this.amount * factor, this.currency);
    }

    divide(divisor) {
        validateNumber(divisor, "divisor");

        if (divisor === 0) {
            throw new RangeError("Division by zero.");
        }

        return new Money(this.amount / divisor, this.currency);
    }

    compare(other) {
        this.#assertCompatible(other);

        return this.amount < other.amount ? -1 :
            this.amount > other.amount ? 1 : 0;
    }

    equals(other) {
        return other instanceof Money &&
            this.currency === other.currency &&
            this.amount === other.amount;
    }

    toString() {
        return `${this.currency} ${this.amount.toFixed(2)}`;
    }

    toJSON() {
        return {
            amount: this.amount,
            currency: this.currency
        };
    }
}

class Vector {
    #values;

    constructor(values) {
        if (!Array.isArray(values) || values.length === 0) {
            throw new TypeError("Vector requires a non-empty array.");
        }

        this.#values = Object.freeze(
            values.map((value, index) =>
                validateNumber(value, `element ${index}`)
            )
        );

        Object.freeze(this);
    }

    get dimension() {
        return this.#values.length;
    }

    toArray() {
        return [...this.#values];
    }

    #assertCompatible(other) {
        if (!(other instanceof Vector)) {
            throw new TypeError("Expected Vector object.");
        }

        if (this.dimension !== other.dimension) {
            throw new DimensionError("Vector dimensions do not match.");
        }
    }

    add(other) {
        this.#assertCompatible(other);

        return new Vector(
            this.#values.map((value, index) =>
                value + other.#values[index]
            )
        );
    }

    subtract(other) {
        this.#assertCompatible(other);

        return new Vector(
            this.#values.map((value, index) =>
                value - other.#values[index]
            )
        );
    }

    scale(factor) {
        validateNumber(factor, "factor");

        return new Vector(
            this.#values.map(value => value * factor)
        );
    }

    dot(other) {
        this.#assertCompatible(other);

        return this.#values.reduce(
            (sum, value, index) =>
                sum + value * other.#values[index],
            0
        );
    }

    magnitude() {
        return Math.hypot(...this.#values);
    }

    equals(other) {
        return other instanceof Vector &&
            this.dimension === other.dimension &&
            this.#values.every(
                (value, index) => value === other.#values[index]
            );
    }

    toString() {
        return `(${this.#values.join(", ")})`;
    }
}

class CalculationEngine extends EventEmitter {
    #operations = new Map();
    #history = [];

    constructor() {
        super();

        this.register("money-add", (a, b) => a.add(b));
        this.register("money-subtract", (a, b) => a.subtract(b));
        this.register("vector-add", (a, b) => a.add(b));
        this.register("vector-dot", (a, b) => a.dot(b));
        this.register("vector-scale", (a, factor) => a.scale(factor));
    }

    register(name, operation) {
        if (typeof name !== "string" || name.length === 0) {
            throw new TypeError("Operation name is required.");
        }

        if (typeof operation !== "function") {
            throw new TypeError("Operation must be a function.");
        }

        if (this.#operations.has(name)) {
            throw new DomainError(`Operation already registered: ${name}`);
        }

        this.#operations.set(name, operation);
    }

    async execute(name, ...args) {
        const operation = this.#operations.get(name);

        if (!operation) {
            throw new DomainError(`Unknown operation: ${name}`);
        }

        try {
            const result = await Promise.resolve(operation(...args));

            const record = Object.freeze({
                operation: name,
                result,
                timestamp: new Date().toISOString()
            });

            this.#history.push(record);
            this.emit("calculation-completed", record);

            return result;
        } catch (error) {
            this.emit("calculation-failed", {
                operation: name,
                message: error.message
            });

            throw error;
        }
    }

    get history() {
        return Object.freeze([...this.#history]);
    }
}

async function main() {
    const engine = new CalculationEngine();

    engine.on("calculation-completed", record => {
        console.log(`[SUCCESS] ${record.operation}`);
    });

    engine.on("calculation-failed", record => {
        console.error(`[FAILURE] ${record.operation}: ${record.message}`);
    });

    console.log("=== Monetary Calculations ===");

    const salary = new Money(75000.50);
    const allowance = new Money(12500.25);

    const gross = await engine.execute(
        "money-add",
        salary,
        allowance
    );

    const net = gross.subtract(new Money(5000));

    console.log("Salary:", salary.toString());
    console.log("Gross:", gross.toString());
    console.log("Net:", net.toString());
    console.log("Net multiplied by 2:", net.multiply(2).toString());
    console.log("Comparison:", net.compare(salary));

    console.log("\n=== Vector Calculations ===");

    const first = new Vector([3, 4, 5]);
    const second = new Vector([1, 2, 3]);

    console.log("Addition:",
        (await engine.execute("vector-add", first, second)).toString()
    );

    console.log("Dot product:",
        await engine.execute("vector-dot", first, second)
    );

    console.log("Scaled vector:",
        (await engine.execute("vector-scale", first, 2)).toString()
    );

    console.log("Magnitude:", first.magnitude());

    console.log("\n=== Error Handling ===");

    try {
        await engine.execute(
            "money-add",
            new Money(100, "INR"),
            new Money(100, "USD")
        );
    } catch (error) {
        console.log("Expected error:", error.message);
    }

    try {
        first.add(new Vector([1, 2]));
    } catch (error) {
        console.log("Expected error:", error.message);
    }

    console.log("\n=== Execution History ===");
    console.log(JSON.stringify(
        engine.history.map(record => ({
            operation: record.operation,
            timestamp: record.timestamp
        })),
        null,
        2
    ));

    console.log("\nAll operations completed.");
}

main().catch(error => {
    console.error("Application failure:", error.message);
    process.exitCode = 1;
});
