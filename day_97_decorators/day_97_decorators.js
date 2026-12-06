"use strict";

/*
 * decorators.js
 *
 * JavaScript perspective on Python-style decorators.
 *
 * JavaScript functions are first-class objects. Higher-order functions
 * can wrap behavior without requiring experimental decorator syntax.
 *
 * Features:
 * - Higher-order functions
 * - Function metadata
 * - Parameterized wrappers
 * - Class-based decorators
 * - Execution instrumentation
 * - Memoization
 * - Retry with asynchronous Promises
 * - Authorization
 * - Validation
 * - Event-driven execution
 * - Asynchronous decorators
 * - Error handling
 *
 * Runtime: Node.js 18+
 * Dependencies: None
 */

const assert = require("node:assert/strict");
const { performance } = require("node:perf_hooks");
const { EventEmitter } = require("node:events");

// ============================================================
// 1. FUNCTION METADATA
// ============================================================

function defineMetadata(fn, metadata = {}) {
    if (typeof fn !== "function") {
        throw new TypeError("Expected a function");
    }

    Object.defineProperty(fn, "metadata", {
        value: Object.freeze({ ...metadata }),
        enumerable: true,
        configurable: false,
        writable: false
    });

    return fn;
}

function wrapFunction(fn, handler, name = fn.name) {
    if (typeof fn !== "function" || typeof handler !== "function") {
        throw new TypeError("Function and handler are required");
    }

    const wrapped = function (...args) {
        return handler.call(this, fn, args);
    };

    Object.defineProperty(wrapped, "name", {
        value: name || "wrappedFunction"
    });

    defineMetadata(wrapped, {
        originalFunction: fn.name,
        decorated: true
    });

    return wrapped;
}

function greet(name) {
    return `Hello, ${name}`;
}

console.log("1. BASIC WRAPPER:", greet("Developer"));


// ============================================================
// 2. EXECUTION LOGGING
// ============================================================

function withLogging(fn) {
    return wrapFunction(
        fn,
        (original, args) => {
            console.log(`Executing ${original.name}`);

            try {
                const result = original(...args);

                if (result instanceof Promise) {
                    return result.catch(error => {
                        console.error(error.message);
                        throw error;
                    });
                }

                console.log("Execution completed");
                return result;
            } catch (error) {
                console.error(error.message);
                throw error;
            }
        }
    );
}

const calculateTotal = withLogging((price, quantity) => {
    if (price < 0 || quantity < 0) {
        throw new RangeError("Negative values are not allowed");
    }

    return price * quantity;
});

console.log("2. TOTAL:", calculateTotal(100, 5));


// ============================================================
// 3. PARAMETERIZED DECORATOR
// ============================================================

function repeat(times) {
    if (!Number.isSafeInteger(times) || times < 1 || times > 100) {
        throw new RangeError("times must be an integer from 1 to 100");
    }

    return function (fn) {
        if (typeof fn !== "function") {
            throw new TypeError("A function is required");
        }

        return function (...args) {
            return Array.from(
                { length: times },
                () => fn.apply(this, args)
            );
        };
    };
}

const generateReferences = repeat(3)(() => {
    return `REF-${Math.floor(Math.random() * 9000 + 1000)}`;
});

console.log("3. REPEATED EXECUTION:", generateReferences());


// ============================================================
// 4. CLASS-BASED WRAPPER
// ============================================================

class CallCounter {
    constructor(fn) {
        if (typeof fn !== "function") {
            throw new TypeError("A function is required");
        }

        this.fn = fn;
        this.count = 0;

        return this.invoke.bind(this);
    }

    invoke(...args) {
        this.count++;
        return this.fn(...args);
    }
}

function createCallCounter(fn) {
    const counter = new CallCounter(fn);

    return {
        execute: counter,
        get count() {
            return counter.count;
        }
    };
}

const trackedMultiply = createCallCounter((a, b) => a * b);

trackedMultiply.execute(4, 5);
trackedMultiply.execute(6, 7);

console.log("4. CALL COUNT:", trackedMultiply.count);


// ============================================================
// 5. PERFORMANCE DECORATOR
// ============================================================

function measureTime(fn) {
    return function (...args) {
        const start = performance.now();

        try {
            return fn.apply(this, args);
        } finally {
            console.log(
                `${fn.name || "anonymous"}: ` +
                `${(performance.now() - start).toFixed(3)} ms`
            );
        }
    };
}

const sumNumbers = measureTime(limit => {
    if (!Number.isSafeInteger(limit) || limit < 0) {
        throw new RangeError("Invalid limit");
    }

    let result = 0;

    for (let i = 0; i < limit; i++) {
        result += i;
    }

    return result;
});

console.log("5. SUM:", sumNumbers(100000));


// ============================================================
// 6. MEMOIZATION WITH LRU-LIKE EVICTION
// ============================================================

function memoize(fn, maxEntries = 256) {
    if (typeof fn !== "function") {
        throw new TypeError("Expected a function");
    }

    if (!Number.isSafeInteger(maxEntries) || maxEntries < 1) {
        throw new RangeError("maxEntries must be positive");
    }

    const cache = new Map();

    function wrapped(...args) {
        // JSON serialization is restricted to simple primitive inputs.
        // Complex objects require an explicit stable key strategy.
        const key = JSON.stringify(args);

        if (cache.has(key)) {
            const value = cache.get(key);

            cache.delete(key);
            cache.set(key, value);

            return value;
        }

        const result = fn.apply(this, args);

        if (result instanceof Promise) {
            throw new TypeError("Use asyncMemoize for Promise results");
        }

        if (cache.size >= maxEntries) {
            const oldestKey = cache.keys().next().value;
            cache.delete(oldestKey);
        }

        cache.set(key, result);
        return result;
    }

    wrapped.clearCache = () => cache.clear();
    wrapped.cacheSize = () => cache.size;

    return wrapped;
}

const fibonacci = memoize(function fib(number) {
    if (!Number.isSafeInteger(number) || number < 0 || number > 1000) {
        throw new RangeError("Number must be between 0 and 1000");
    }

    if (number < 2) return number;

    return fib(number - 1) + fib(number - 2);
});

console.log("6. FIBONACCI:", fibonacci(35));
console.log("CACHE SIZE:", fibonacci.cacheSize());


// ============================================================
// 7. ASYNCHRONOUS MEMOIZATION
// ============================================================

function asyncMemoize(fn, maxEntries = 100) {
    const cache = new Map();

    return async function (...args) {
        const key = JSON.stringify(args);

        if (cache.has(key)) {
            return cache.get(key);
        }

        // Store the Promise immediately to prevent duplicate concurrent work.
        const pending = Promise.resolve().then(
            () => fn.apply(this, args)
        );

        cache.set(key, pending);

        try {
            const result = await pending;

            if (cache.size > maxEntries) {
                const oldestKey = cache.keys().next().value;

                if (oldestKey !== key) {
                    cache.delete(oldestKey);
                }
            }

            return result;
        } catch (error) {
            // Failed operations must not remain permanently cached.
            if (cache.get(key) === pending) {
                cache.delete(key);
            }

            throw error;
        }
    };
}


// ============================================================
// 8. RETRY DECORATOR
// ============================================================

function retry({
    attempts = 3,
    delay = 100,
    retryOn = [Error]
} = {}) {
    if (!Number.isSafeInteger(attempts) || attempts < 1 || attempts > 10) {
        throw new RangeError("Invalid attempts");
    }

    if (!Number.isFinite(delay) || delay < 0 || delay > 30000) {
        throw new RangeError("Invalid delay");
    }

    return function (fn) {
        return async function (...args) {
            for (let attempt = 0; attempt < attempts; attempt++) {
                try {
                    return await fn.apply(this, args);
                } catch (error) {
                    const allowed = retryOn.some(
                        ErrorType => error instanceof ErrorType
                    );

                    if (!allowed || attempt === attempts - 1) {
                        throw error;
                    }

                    const wait = Math.min(
                        delay * (2 ** attempt),
                        10000
                    );

                    await new Promise(resolve => setTimeout(resolve, wait));
                }
            }

            throw new Error("Unreachable retry state");
        };
    };
}


// ============================================================
// 9. VALIDATION WRAPPER
// ============================================================

function validateArguments(validators) {
    if (!Array.isArray(validators)) {
        throw new TypeError("Validators must be an array");
    }

    return function (fn) {
        return function (...args) {
            validators.forEach((validator, index) => {
                if (typeof validator !== "function") {
                    throw new TypeError("Invalid validator");
                }

                if (!validator(args[index])) {
                    throw new TypeError(
                        `Argument ${index} failed validation`
                    );
                }
            });

            return fn.apply(this, args);
        };
    };
}

const calculatePercentage = validateArguments([
    value => typeof value === "number" &&
        Number.isFinite(value) &&
        value > 0
])(value => value / 100);

console.log("9. PERCENTAGE:", calculatePercentage(500));


// ============================================================
// 10. ROLE-BASED AUTHORIZATION
// ============================================================

function requireRole(requiredRole) {
    if (typeof requiredRole !== "string" || !requiredRole.trim()) {
        throw new TypeError("A role is required");
    }

    return function (fn) {
        return function (context, ...args) {
            if (!context || !context.user) {
                throw new Error("Authentication required");
            }

            const roles = context.user.roles;

            if (!Array.isArray(roles) || !roles.includes(requiredRole)) {
                throw new Error("Authorization denied");
            }

            return fn.apply(this, args);
        };
    };
}

const deleteRepository = requireRole("administrator")(
    repositoryId => `Deleted repository ${repositoryId}`
);

const adminContext = {
    user: {
        username: "admin",
        roles: ["administrator"]
    }
};

console.log(
    "10. AUTHORIZATION:",
    deleteRepository(adminContext, 101)
);


// ============================================================
// 11. EVENT-DRIVEN DECORATOR PIPELINE
// ============================================================

class DecoratorPipeline extends EventEmitter {
    constructor() {
        super();
        this.handlers = new Map();
    }

    register(name, fn) {
        if (typeof name !== "string" || !name.trim()) {
            throw new TypeError("Handler name is required");
        }

        if (typeof fn !== "function") {
            throw new TypeError("Handler must be callable");
        }

        if (this.handlers.has(name)) {
            throw new Error(`Handler already exists: ${name}`);
        }

        this.handlers.set(name, fn);
    }

    async execute(name, ...args) {
        const handler = this.handlers.get(name);

        if (!handler) {
            throw new Error(`Unknown handler: ${name}`);
        }

        this.emit("started", { name });

        try {
            const result = await handler(...args);

            this.emit("completed", { name, result });
            return result;
        } catch (error) {
            this.emit("failed", { name, message: error.message });
            throw error;
        }
    }
}

const pipeline = new DecoratorPipeline();

pipeline.on("started", event => {
    console.log("PIPELINE STARTED:", event.name);
});

pipeline.on("completed", event => {
    console.log("PIPELINE COMPLETED:", event.name);
});

pipeline.on("failed", event => {
    console.error("PIPELINE FAILED:", event.message);
});

pipeline.register("repository-audit", async repositoryId => {
    if (!Number.isSafeInteger(repositoryId) || repositoryId <= 0) {
        throw new RangeError("Invalid repository ID");
    }

    return {
        repositoryId,
        audited: true
    };
});


// ============================================================
// 12. DECORATOR COMPOSITION
// ============================================================

function compose(...decorators) {
    if (!decorators.every(item => typeof item === "function")) {
        throw new TypeError("All decorators must be functions");
    }

    return function (fn) {
        return decorators.reduceRight(
            (current, decorator) => decorator(current),
            fn
        );
    };
}

const decorateStatus = compose(
    fn => (...args) => `RESULT: ${fn(...args)}`,
    fn => (...args) => fn(...args).toUpperCase()
);

const describeStatus = decorateStatus(() => "operation completed");

console.log("12. COMPOSITION:", describeStatus());


// ============================================================
// 13. ASYNCHRONOUS LOGGING DECORATOR
// ============================================================

function asyncLogging(fn) {
    return async function (...args) {
        const start = performance.now();

        try {
            const result = await fn.apply(this, args);

            console.log(
                `Async ${fn.name} completed in ` +
                `${(performance.now() - start).toFixed(3)} ms`
            );

            return result;
        } catch (error) {
            console.error(`Async ${fn.name} failed:`, error.message);
            throw error;
        }
    };
}

const fetchRepository = asyncLogging(async repositoryId => {
    if (!Number.isSafeInteger(repositoryId) || repositoryId <= 0) {
        throw new RangeError("Invalid repository ID");
    }

    await new Promise(resolve => setTimeout(resolve, 30));

    return {
        id: repositoryId,
        status: "available"
    };
});


// ============================================================
// 14. TESTING
// ============================================================

async function runTests() {
    assert.equal(calculateTotal(10, 5), 50);
    assert.equal(calculatePercentage(200), 2);
    assert.equal(fibonacci(10), 55);
    assert.equal(trackedMultiply.execute(2, 3), 6);

    assert.throws(
        () => calculateTotal(-1, 5),
        RangeError
    );

    assert.throws(
        () => calculatePercentage(-10),
        TypeError
    );

    assert.throws(
        () => deleteRepository(
            { user: { roles: ["developer"] } },
            100
        ),
        /Authorization denied/
    );

    const asyncCached = asyncMemoize(async value => value * 2);

    const results = await Promise.all([
        asyncCached(10),
        asyncCached(10),
        asyncCached(10)
    ]);

    assert.deepEqual(results, [20, 20, 20]);

    let attempts = 0;

    const unstableOperation = retry({
        attempts: 3,
        delay: 10,
        retryOn: [Error]
    })(async () => {
        attempts++;

        if (attempts < 3) {
            throw new Error("Temporary failure");
        }

        return "success";
    });

    assert.equal(await unstableOperation(), "success");
    assert.equal(attempts, 3);

    const eventResult = await pipeline.execute(
        "repository-audit",
        101
    );

    assert.equal(eventResult.audited, true);

    const repository = await fetchRepository(101);
    assert.equal(repository.status, "available");

    console.log("All JavaScript tests passed.");
}

runTests().catch(error => {
    console.error("Test execution failed:", error);
    process.exitCode = 1;
});
