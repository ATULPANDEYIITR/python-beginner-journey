"use strict";

/*
 * TYPE HINTS IN PYTHON
 *
 * Complementary JavaScript implementation:
 * Runtime contracts, schema validation, type descriptors,
 * repository records, generic-style collections, event-driven
 * validation and asynchronous contract processing.
 *
 * Runtime: Node.js 18+
 * Dependencies: None
 *
 * Run:
 * node type_hints.js
 */

const assert = require("node:assert/strict");
const fs = require("node:fs/promises");

// ---------------------------------------------------------
// 1. Runtime type descriptors
// ---------------------------------------------------------

const Types = Object.freeze({
    STRING: "string",
    NUMBER: "number",
    INTEGER: "integer",
    BOOLEAN: "boolean",
    ARRAY: "array",
    OBJECT: "object",
    NULL: "null",
    ANY: "any"
});

class TypeValidationError extends Error {
    constructor(message, path = "$") {
        super(`${path}: ${message}`);
        this.name = "TypeValidationError";
        this.path = path;
    }
}

function validatePrimitive(value, expected, path = "$") {
    const valid = {
        string: typeof value === "string",
        number: typeof value === "number" && Number.isFinite(value),
        integer: Number.isSafeInteger(value),
        boolean: typeof value === "boolean",
        array: Array.isArray(value),
        object:
            value !== null &&
            typeof value === "object" &&
            !Array.isArray(value),
        null: value === null,
        any: true
    };

    if (!(expected in valid)) {
        throw new TypeError(`Unknown type descriptor: ${expected}`);
    }

    if (!valid[expected]) {
        throw new TypeValidationError(
            `Expected ${expected}, received ${value === null ? "null" : typeof value}`,
            path
        );
    }

    return value;
}

// ---------------------------------------------------------
// 2. Union and optional type descriptors
// ---------------------------------------------------------

function union(...descriptors) {
    if (descriptors.length === 0) {
        throw new TypeError("Union requires at least one type.");
    }

    return Object.freeze({
        kind: "union",
        descriptors
    });
}

function optional(descriptor) {
    return union(descriptor, Types.NULL);
}

function validateType(value, descriptor, path = "$") {
    if (typeof descriptor === "string") {
        return validatePrimitive(value, descriptor, path);
    }

    if (!descriptor || typeof descriptor !== "object") {
        throw new TypeError("Invalid type descriptor.");
    }

    switch (descriptor.kind) {
        case "union": {
            const errors = [];

            for (const candidate of descriptor.descriptors) {
                try {
                    return validateType(value, candidate, path);
                } catch (error) {
                    errors.push(error.message);
                }
            }

            throw new TypeValidationError(
                `No union alternative matched: ${errors.join("; ")}`,
                path
            );
        }

        case "array": {
            validatePrimitive(value, Types.ARRAY, path);

            value.forEach((item, index) => {
                validateType(
                    item,
                    descriptor.element,
                    `${path}[${index}]`
                );
            });

            return value;
        }

        case "literal": {
            if (!descriptor.values.some(
                allowed => Object.is(allowed, value)
            )) {
                throw new TypeValidationError(
                    `Expected one of ${JSON.stringify(descriptor.values)}`,
                    path
                );
            }

            return value;
        }

        case "object":
            return validateObject(value, descriptor.schema, path);

        default:
            throw new TypeError(
                `Unsupported descriptor kind: ${descriptor.kind}`
            );
    }
}

// ---------------------------------------------------------
// 3. Object schema validation
// ---------------------------------------------------------

function validateObject(value, schema, path = "$") {
    validatePrimitive(value, Types.OBJECT, path);

    const allowedKeys = new Set(
        Object.keys(schema).map(key => key.replace(/\?$/, ""))
    );

    for (const key of Object.keys(value)) {
        if (!allowedKeys.has(key)) {
            throw new TypeValidationError(
                `Unexpected property: ${key}`,
                path
            );
        }
    }

    for (const [declaredKey, descriptor] of Object.entries(schema)) {
        const isOptional = declaredKey.endsWith("?");
        const key = declaredKey.replace(/\?$/, "");

        if (!Object.hasOwn(value, key)) {
            if (isOptional) {
                continue;
            }

            throw new TypeValidationError(
                `Missing required property: ${key}`,
                path
            );
        }

        validateType(
            value[key],
            descriptor,
            `${path}.${key}`
        );
    }

    return value;
}

// ---------------------------------------------------------
// 4. Typed repository schema
// ---------------------------------------------------------

const RepositorySchema = Object.freeze({
    repositoryId: Types.INTEGER,
    name: Types.STRING,
    language: Types.STRING,
    active: Types.BOOLEAN,
    description: optional(Types.STRING)
});

const CommitSchema = Object.freeze({
    hash: Types.STRING,
    author: Types.STRING,
    message: Types.STRING,
    filesChanged: Types.INTEGER,
    additions: Types.INTEGER,
    deletions: Types.INTEGER
});

function validateCommit(commit) {
    validateObject(commit, CommitSchema);

    if (!/^[a-f0-9]{7,40}$/.test(commit.hash)) {
        throw new TypeValidationError("Invalid commit hash.");
    }

    if (!commit.author.trim() || !commit.message.trim()) {
        throw new TypeValidationError(
            "Author and commit message are required."
        );
    }

    for (const field of [
        "filesChanged",
        "additions",
        "deletions"
    ]) {
        if (commit[field] < 0) {
            throw new TypeValidationError(
                `${field} cannot be negative.`
            );
        }
    }

    return Object.freeze({ ...commit });
}

// ---------------------------------------------------------
// 5. Literal-style contracts and enums
// ---------------------------------------------------------

const ReviewStatus = Object.freeze({
    PENDING: "pending",
    APPROVED: "approved",
    REJECTED: "rejected"
});

const DeploymentStatus = Object.freeze({
    PENDING: "pending",
    RUNNING: "running",
    COMPLETED: "completed",
    FAILED: "failed"
});

function validateEnum(value, enumObject) {
    if (!Object.values(enumObject).includes(value)) {
        throw new TypeValidationError(
            `Invalid enum value: ${value}`
        );
    }

    return value;
}

// ---------------------------------------------------------
// 6. Immutable domain model
// ---------------------------------------------------------

class Repository {
    #commits = [];

    constructor(data) {
        validateObject(data, RepositorySchema);

        if (data.repositoryId <= 0) {
            throw new TypeValidationError(
                "Repository ID must be positive."
            );
        }

        if (!data.name.trim() || !data.language.trim()) {
            throw new TypeValidationError(
                "Name and language are required."
            );
        }

        this.repositoryId = data.repositoryId;
        this.name = data.name.trim();
        this.language = data.language.trim();
        this.active = data.active;
        this.description = data.description ?? null;
    }

    addCommit(commit) {
        const validated = validateCommit(commit);

        if (this.#commits.some(
            existing => existing.hash === validated.hash
        )) {
            throw new Error("Duplicate commit hash.");
        }

        this.#commits.push(validated);
    }

    get commits() {
        return Object.freeze([...this.#commits]);
    }

    get totalChanges() {
        return this.#commits.reduce(
            (total, commit) =>
                total + commit.additions + commit.deletions,
            0
        );
    }

    toJSON() {
        return {
            repositoryId: this.repositoryId,
            name: this.name,
            language: this.language,
            active: this.active,
            description: this.description,
            commits: this.commits
        };
    }
}

// ---------------------------------------------------------
// 7. Generic-style typed map
// ---------------------------------------------------------

class TypedMap {
    #records = new Map();

    constructor(keyValidator, valueValidator) {
        if (
            typeof keyValidator !== "function" ||
            typeof valueValidator !== "function"
        ) {
            throw new TypeError("Validators must be functions.");
        }

        this.keyValidator = keyValidator;
        this.valueValidator = valueValidator;
    }

    set(key, value) {
        this.keyValidator(key);
        this.valueValidator(value);
        this.#records.set(key, value);
    }

    get(key) {
        this.keyValidator(key);
        return this.#records.get(key);
    }

    delete(key) {
        this.keyValidator(key);
        return this.#records.delete(key);
    }

    get size() {
        return this.#records.size;
    }

    entries() {
        return [...this.#records.entries()];
    }
}

// ---------------------------------------------------------
// 8. Structural contracts
// ---------------------------------------------------------

function implementsStorageContract(storage) {
    return (
        storage !== null &&
        typeof storage.save === "function" &&
        typeof storage.load === "function"
    );
}

class MemoryStorage {
    #repositories = new Map();

    save(repository) {
        if (!(repository instanceof Repository)) {
            throw new TypeError("Expected Repository instance.");
        }

        this.#repositories.set(
            repository.repositoryId,
            repository
        );
    }

    load(repositoryId) {
        return this.#repositories.get(repositoryId) ?? null;
    }
}

async function persist(storage, repository) {
    if (!implementsStorageContract(storage)) {
        throw new TypeError("Storage contract not satisfied.");
    }

    return storage.save(repository);
}

// ---------------------------------------------------------
// 9. Function contracts
// ---------------------------------------------------------

function createTypedFunction(
    argumentValidators,
    resultValidator,
    implementation
) {
    if (
        !Array.isArray(argumentValidators) ||
        typeof resultValidator !== "function" ||
        typeof implementation !== "function"
    ) {
        throw new TypeError("Invalid function contract.");
    }

    return (...args) => {
        if (args.length !== argumentValidators.length) {
            throw new TypeError("Incorrect argument count.");
        }

        args.forEach((argument, index) => {
            argumentValidators[index](argument);
        });

        const result = implementation(...args);
        resultValidator(result);

        return result;
    };
}

const addIntegers = createTypedFunction(
    [
        value => validatePrimitive(value, Types.INTEGER),
        value => validatePrimitive(value, Types.INTEGER)
    ],
    value => validatePrimitive(value, Types.INTEGER),
    (a, b) => a + b
);

// ---------------------------------------------------------
// 10. Event-driven validation
// ---------------------------------------------------------

class TypeContractEventEmitter {
    #listeners = new Map();

    on(eventName, listener) {
        if (typeof eventName !== "string" || !eventName.trim()) {
            throw new TypeError("Invalid event name.");
        }

        if (typeof listener !== "function") {
            throw new TypeError("Listener must be a function.");
        }

        if (!this.#listeners.has(eventName)) {
            this.#listeners.set(eventName, new Set());
        }

        this.#listeners.get(eventName).add(listener);

        return () => {
            this.#listeners.get(eventName)?.delete(listener);
        };
    }

    emit(eventName, payload) {
        const listeners = this.#listeners.get(eventName);

        if (!listeners) {
            return;
        }

        for (const listener of [...listeners]) {
            listener(payload);
        }
    }
}

// ---------------------------------------------------------
// 11. Asynchronous processing and failure handling
// ---------------------------------------------------------

async function processRepository(
    repository,
    delay = 0
) {
    if (!(repository instanceof Repository)) {
        throw new TypeError("Expected Repository.");
    }

    if (!Number.isSafeInteger(delay) || delay < 0 || delay > 5000) {
        throw new RangeError("Delay must be between 0 and 5000 ms.");
    }

    await new Promise(resolve => setTimeout(resolve, delay));

    return {
        repositoryId: repository.repositoryId,
        name: repository.name,
        commitCount: repository.commits.length,
        totalChanges: repository.totalChanges
    };
}

async function processBatch(repositories) {
    if (!Array.isArray(repositories)) {
        throw new TypeError("Expected an array.");
    }

    return Promise.all(
        repositories.map(repository =>
            processRepository(repository)
        )
    );
}

// ---------------------------------------------------------
// 12. Safe JSON file handling
// ---------------------------------------------------------

async function saveRepository(repository, filename) {
    if (!(repository instanceof Repository)) {
        throw new TypeError("Expected Repository.");
    }

    if (typeof filename !== "string" || !filename.trim()) {
        throw new TypeError("Filename is required.");
    }

    const temporary = `${filename}.tmp`;

    try {
        await fs.writeFile(
            temporary,
            JSON.stringify(repository.toJSON(), null, 2),
            {
                encoding: "utf8",
                flag: "wx",
                mode: 0o600
            }
        );

        await fs.rename(temporary, filename);
    } catch (error) {
        await fs.rm(temporary, { force: true }).catch(() => {});
        throw new Error(
            `Repository persistence failed: ${error.message}`
        );
    }
}

// ---------------------------------------------------------
// 13. Tests
// ---------------------------------------------------------

async function runTests() {
    assert.equal(addIntegers(10, 20), 30);

    assert.throws(
        () => addIntegers("10", 20),
        TypeValidationError
    );

    assert.throws(
        () => validateType("invalid", Types.INTEGER),
        TypeValidationError
    );

    assert.equal(
        validateEnum("approved", ReviewStatus),
        "approved"
    );

    assert.throws(
        () => validateEnum("unknown", ReviewStatus),
        TypeValidationError
    );

    const repository = new Repository({
        repositoryId: 1001,
        name: "type-hints",
        language: "Python",
        active: true
    });

    repository.addCommit({
        hash: "a123456",
        author: "Developer A",
        message: "Add annotations",
        filesChanged: 3,
        additions: 100,
        deletions: 10
    });

    assert.equal(repository.totalChanges, 110);

    assert.throws(
        () => repository.addCommit({
            hash: "a123456",
            author: "Developer B",
            message: "Duplicate",
            filesChanged: 1,
            additions: 1,
            deletions: 0
        }),
        /Duplicate/
    );

    const storage = new MemoryStorage();

    await persist(storage, repository);

    assert.equal(
        storage.load(1001).name,
        "type-hints"
    );

    const typedMap = new TypedMap(
        value => validatePrimitive(value, Types.INTEGER),
        value => validatePrimitive(value, Types.STRING)
    );

    typedMap.set(1, "Python");

    assert.equal(typedMap.get(1), "Python");

    assert.throws(
        () => typedMap.set("1", "Python"),
        TypeValidationError
    );

    const events = new TypeContractEventEmitter();
    let eventReceived = false;

    const unsubscribe = events.on("validated", () => {
        eventReceived = true;
    });

    events.emit("validated", repository);
    assert.equal(eventReceived, true);

    unsubscribe();

    const results = await processBatch([repository]);

    assert.equal(results[0].commitCount, 1);

    assert.throws(
        () => validateObject(
            { name: 10 },
            { name: Types.STRING }
        ),
        TypeValidationError
    );

    return repository;
}

// ---------------------------------------------------------
// 14. Execution
// ---------------------------------------------------------

async function main() {
    try {
        const repository = await runTests();

        console.log("TYPE HINTS: JAVASCRIPT CONTRACT MODEL");
        console.log("=".repeat(48));

        console.log(JSON.stringify(
            await processRepository(repository),
            null,
            2
        ));

        console.log("Runtime validation: passed");
        console.log("Schema validation: passed");
        console.log("Generic-style collections: passed");
        console.log("Event processing: passed");
        console.log("Asynchronous processing: passed");

        await saveRepository(
            repository,
            "javascript_repository_contract.json"
        );

        console.log("All tests passed.");
    } catch (error) {
        console.error(
            `${error.name}: ${error.message}`
        );

        process.exitCode = 1;
    }
}

main();
