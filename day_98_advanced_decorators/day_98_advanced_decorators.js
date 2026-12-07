"use strict";

/*
 * Advanced Decorators
 * Node.js 18+
 *
 * Demonstrates:
 * - Higher-order functions
 * - Function composition
 * - Parameterized decorators
 * - Async retry and timeout
 * - LRU memoization
 * - Execution tracing
 * - Authorization middleware
 * - Event-driven decorator registration
 * - Runtime policy evaluation
 */

const { performance } = require("node:perf_hooks");
const { EventEmitter } = require("node:events");

class DecoratorError extends Error {}
class AuthorizationError extends DecoratorError {}
class TimeoutError extends DecoratorError {}

function validateFunction(fn) {
    if (typeof fn !== "function") {
        throw new TypeError("Decorator requires a function");
    }
}

function compose(...decorators) {
    if (decorators.some(d => typeof d !== "function")) {
        throw new TypeError("All decorators must be functions");
    }

    return function (fn) {
        return decorators.reduceRight(
            (wrapped, decorator) => decorator(wrapped),
            fn
        );
    };
}

function timed(fn) {
    validateFunction(fn);

    return async function (...args) {
        const started = performance.now();
        let success = false;

        try {
            const result = await fn.apply(this, args);
            success = true;
            return result;
        } finally {
            console.log({
                event: "execution",
                function: fn.name || "anonymous",
                durationMs: Number(
                    (performance.now() - started).toFixed(3)
                ),
                success
            });
        }
    };
}

function retry({
    attempts = 3,
    delayMs = 100,
    backoff = 2,
    shouldRetry = () => true
} = {}) {
    if (!Number.isInteger(attempts) || attempts < 1) {
        throw new RangeError("attempts must be a positive integer");
    }

    if (delayMs < 0 || backoff < 1) {
        throw new RangeError("Invalid retry configuration");
    }

    return function (fn) {
        validateFunction(fn);

        return async function (...args) {
            let delay = delayMs;

            for (let attempt = 1; attempt <= attempts; attempt++) {
                try {
                    return await fn.apply(this, args);
                } catch (error) {
                    if (
                        attempt === attempts ||
                        !shouldRetry(error)
                    ) {
                        throw error;
                    }

                    await new Promise(resolve =>
                        setTimeout(resolve, delay)
                    );

                    delay *= backoff;
                }
            }
        };
    };
}

function withTimeout(milliseconds) {
    if (!Number.isFinite(milliseconds) || milliseconds <= 0) {
        throw new RangeError("Timeout must be positive");
    }

    return function (fn) {
        validateFunction(fn);

        return async function (...args) {
            let timer;

            try {
                return await Promise.race([
                    Promise.resolve().then(() =>
                        fn.apply(this, args)
                    ),
                    new Promise((_, reject) => {
                        timer = setTimeout(
                            () => reject(
                                new TimeoutError(
                                    `Operation exceeded ${milliseconds}ms`
                                )
                            ),
                            milliseconds
                        );
                    })
                ]);
            } finally {
                clearTimeout(timer);
            }
        };
    };
}

function memoize(maxSize = 100) {
    if (!Number.isInteger(maxSize) || maxSize < 1) {
        throw new RangeError("maxSize must be positive");
    }

    return function (fn) {
        validateFunction(fn);

        const cache = new Map();

        return function (...args) {
            const key = JSON.stringify(args);

            if (cache.has(key)) {
                const value = cache.get(key);
                cache.delete(key);
                cache.set(key, value);
                return value;
            }

            const result = fn.apply(this, args);

            if (
                result !== null &&
                typeof result === "object" &&
                typeof result.then === "function"
            ) {
                throw new TypeError(
                    "Synchronous memoize cannot cache promises"
                );
            }

            cache.set(key, result);

            if (cache.size > maxSize) {
                cache.delete(cache.keys().next().value);
            }

            return result;
        };
    };
}

function authorize(requiredRole) {
    if (!requiredRole) {
        throw new TypeError("A required role is necessary");
    }

    return function (fn) {
        validateFunction(fn);

        return async function (context, ...args) {
            if (
                !context ||
                !Array.isArray(context.roles) ||
                !context.roles.includes(requiredRole)
            ) {
                throw new AuthorizationError(
                    `Role ${requiredRole} required`
                );
            }

            return fn.call(this, context, ...args);
        };
    };
}

function validate(schema) {
    return function (fn) {
        validateFunction(fn);

        return function (...args) {
            for (const [index, validator] of Object.entries(schema)) {
                const position = Number(index);

                if (
                    !Number.isInteger(position) ||
                    typeof validator !== "function" ||
                    !validator(args[position])
                ) {
                    throw new DecoratorError(
                        `Argument validation failed at position ${index}`
                    );
                }
            }

            return fn.apply(this, args);
        };
    };
}

class DecoratorRegistry extends EventEmitter {
    constructor() {
        super();
        this.decorators = new Map();
    }

    register(name, decorator) {
        if (
            typeof name !== "string" ||
            !name.trim() ||
            typeof decorator !== "function"
        ) {
            throw new TypeError("Invalid decorator registration");
        }

        if (this.decorators.has(name)) {
            throw new DecoratorError(
                `Decorator already registered: ${name}`
            );
        }

        this.decorators.set(name, decorator);
        this.emit("registered", { name });
    }

    apply(name, fn) {
        const decorator = this.decorators.get(name);

        if (!decorator) {
            throw new DecoratorError(
                `Unknown decorator: ${name}`
            );
        }

        return decorator(fn);
    }

    applyPipeline(names, fn) {
        return compose(
            ...names.map(name => {
                const decorator = this.decorators.get(name);

                if (!decorator) {
                    throw new DecoratorError(
                        `Unknown decorator: ${name}`
                    );
                }

                return decorator;
            })
        )(fn);
    }
}

class DeploymentService {
    constructor() {
        this.deployments = [];
    }

    async deploy(context, application, version) {
        if (!application || !version) {
            throw new TypeError(
                "Application and version are required"
            );
        }

        const deployment = {
            application,
            version,
            status: "DEPLOYED",
            timestamp: new Date().toISOString()
        };

        this.deployments.push(deployment);
        return deployment;
    }
}

async function main() {
    const registry = new DecoratorRegistry();

    registry.on("registered", event => {
        console.log("Registered decorator:", event.name);
    });

    registry.register("timed", timed);
    registry.register("retry", retry({
        attempts: 3,
        delayMs: 10
    }));

    registry.register("timeout", withTimeout(2000));

    const service = new DeploymentService();

    const protectedDeployment = compose(
        timed,
        authorize("release-manager"),
        registry.apply("retry"),
        registry.apply("timeout")
    )(service.deploy);

    const administrator = {
        userId: "user-1001",
        roles: ["release-manager"]
    };

    const deployment = await protectedDeployment.call(
        service,
        administrator,
        "payment-service",
        "2.5.0"
    );

    console.log("Deployment:", deployment);

    const cachedSquare = memoize(32)(
        function square(number) {
            return number * number;
        }
    );

    console.log("Square:", cachedSquare(12));
    console.log("Cached square:", cachedSquare(12));

    const validatedAddition = validate({
        0: Number.isFinite,
        1: Number.isFinite
    })((a, b) => a + b);

    console.log("Addition:", validatedAddition(10, 20));

    try {
        validatedAddition(10, "invalid");
    } catch (error) {
        console.log("Validation rejected:", error.message);
    }

    try {
        const unauthorized = compose(
            authorize("administrator")
        )(service.deploy);

        await unauthorized(
            { userId: "user-2001", roles: ["developer"] },
            "database",
            "1.0"
        );
    } catch (error) {
        console.log("Access rejected:", error.message);
    }

    try {
        registry.apply("missing", service.deploy);
    } catch (error) {
        console.log("Registry rejected:", error.message);
    }

    console.log("All JavaScript demonstrations completed.");
}

main().catch(error => {
    console.error("Execution failed:", error);
    process.exitCode = 1;
});
