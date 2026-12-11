'use strict';

/**
 * Advanced Type Hints: Runtime Contract Engineering
 *
 * Node.js 18+
 *
 * JavaScript has no native static type-hint system equivalent to Python.
 * This implementation uses JSDoc contracts, runtime validators,
 * discriminated objects, generic-style repository interfaces,
 * asynchronous workflows and event-driven validation.
 *
 * Run:
 *     node advanced_types.js
 */

const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const path = require('node:path');
const { EventEmitter } = require('node:events');
const { randomUUID } = require('node:crypto');

// ---------------------------------------------------------------------
// 1. Constants and domain contracts
// ---------------------------------------------------------------------

/**
 * @typedef {'development'|'testing'|'production'} Environment
 * @typedef {'pending'|'approved'|'changes_requested'|'dismissed'} ReviewState
 * @typedef {'low'|'medium'|'high'|'critical'} Severity
 *
 * @typedef {string|number|boolean|null|JSONValue[]|{[key:string]:JSONValue}} JSONValue
 *
 * @typedef {Object} User
 * @property {number} id
 * @property {string} username
 * @property {boolean} active
 *
 * @typedef {Object} Review
 * @property {number} id
 * @property {number} reviewerId
 * @property {ReviewState} state
 * @property {string} comment
 * @property {string} commitHash
 *
 * @typedef {Object} StatusCheck
 * @property {string} name
 * @property {'success'|'failure'|'pending'} status
 */

const ENVIRONMENTS = new Set([
    'development',
    'testing',
    'production',
]);

const REVIEW_STATES = new Set([
    'pending',
    'approved',
    'changes_requested',
    'dismissed',
]);

const STATUS_STATES = new Set([
    'success',
    'failure',
    'pending',
]);

const MAX_COMMENT_LENGTH = 4000;
const MAX_PAGE_SIZE = 100;

// ---------------------------------------------------------------------
// 2. Runtime validation
// ---------------------------------------------------------------------

class ContractError extends Error {
    constructor(message, field = 'unknown') {
        super(message);
        this.name = 'ContractError';
        this.field = field;
    }
}

/**
 * @param {unknown} value
 * @returns {value is User}
 */
function isUser(value) {
    return (
        typeof value === 'object' &&
        value !== null &&
        Number.isSafeInteger(value.id) &&
        value.id > 0 &&
        typeof value.username === 'string' &&
        value.username.trim().length > 0 &&
        typeof value.active === 'boolean'
    );
}

/**
 * @param {unknown} value
 * @returns {value is Review}
 */
function isReview(value) {
    return (
        typeof value === 'object' &&
        value !== null &&
        Number.isSafeInteger(value.id) &&
        value.id > 0 &&
        Number.isSafeInteger(value.reviewerId) &&
        value.reviewerId > 0 &&
        REVIEW_STATES.has(value.state) &&
        typeof value.comment === 'string' &&
        value.comment.length <= MAX_COMMENT_LENGTH &&
        typeof value.commitHash === 'string' &&
        /^[a-f0-9]{40}$/i.test(value.commitHash)
    );
}

/**
 * @param {unknown} value
 * @returns {value is StatusCheck}
 */
function isStatusCheck(value) {
    return (
        typeof value === 'object' &&
        value !== null &&
        typeof value.name === 'string' &&
        value.name.trim().length > 0 &&
        STATUS_STATES.has(value.status)
    );
}

/**
 * @param {unknown} value
 * @param {number} depth
 * @returns {value is JSONValue}
 */
function isJSONValue(value, depth = 0) {
    if (depth > 32) return false;

    if (
        value === null ||
        typeof value === 'string' ||
        typeof value === 'boolean'
    ) {
        return true;
    }

    if (typeof value === 'number') {
        return Number.isFinite(value);
    }

    if (Array.isArray(value)) {
        return value.every(item => isJSONValue(item, depth + 1));
    }

    if (typeof value === 'object') {
        const prototype = Object.getPrototypeOf(value);

        if (
            prototype !== Object.prototype &&
            prototype !== null
        ) {
            return false;
        }

        return Object.entries(value).every(
            ([key, item]) =>
                key.length > 0 &&
                isJSONValue(item, depth + 1)
        );
    }

    return false;
}

function requirePositiveInteger(value, field) {
    if (!Number.isSafeInteger(value) || value <= 0) {
        throw new ContractError(
            `${field} must be a positive safe integer`,
            field
        );
    }
}

function validateEnvironment(value) {
    if (!ENVIRONMENTS.has(value)) {
        throw new ContractError('Invalid environment', 'environment');
    }

    return value;
}

// ---------------------------------------------------------------------
// 3. Immutable domain objects
// ---------------------------------------------------------------------

class UserAccount {
    constructor(id, username, active = true) {
        requirePositiveInteger(id, 'id');

        if (
            typeof username !== 'string' ||
            !username.trim() ||
            username.length > 128
        ) {
            throw new ContractError('Invalid username', 'username');
        }

        if (typeof active !== 'boolean') {
            throw new ContractError('Invalid active flag', 'active');
        }

        this.id = id;
        this.username = username.trim();
        this.active = active;

        Object.freeze(this);
    }

    toJSON() {
        return {
            id: this.id,
            username: this.username,
            active: this.active,
        };
    }
}

class Repository {
    constructor(id, name, ownerId, environment) {
        requirePositiveInteger(id, 'id');
        requirePositiveInteger(ownerId, 'ownerId');

        if (!name || typeof name !== 'string' || name.trim().length > 128) {
            throw new ContractError('Invalid repository name', 'name');
        }

        this.id = id;
        this.name = name.trim();
        this.ownerId = ownerId;
        this.environment = validateEnvironment(environment);

        Object.freeze(this);
    }
}

// ---------------------------------------------------------------------
// 4. Generic-style asynchronous repository
// ---------------------------------------------------------------------

class EntityStore {
    #records = new Map();

    /**
     * @template T
     * @param {number} id
     * @param {T} entity
     * @returns {T}
     */
    save(id, entity) {
        requirePositiveInteger(id, 'id');

        if (entity === null || entity === undefined) {
            throw new ContractError('Entity cannot be empty', 'entity');
        }

        this.#records.set(id, entity);
        return entity;
    }

    /**
     * @template T
     * @param {number} id
     * @returns {Promise<T|undefined>}
     */
    async find(id) {
        await Promise.resolve();
        return this.#records.get(id);
    }

    delete(id) {
        return this.#records.delete(id);
    }

    values() {
        return Object.freeze([...this.#records.values()]);
    }

    get size() {
        return this.#records.size;
    }
}

// ---------------------------------------------------------------------
// 5. Discriminated result types
// ---------------------------------------------------------------------

/**
 * @typedef {{ok:true,value:unknown}} Success
 * @typedef {{ok:false,error:string,code:string}} Failure
 * @typedef {Success|Failure} Result
 */

/**
 * @param {unknown} value
 * @returns {Success}
 */
function success(value) {
    return Object.freeze({ ok: true, value });
}

/**
 * @param {string} error
 * @param {string} code
 * @returns {Failure}
 */
function failure(error, code) {
    return Object.freeze({ ok: false, error, code });
}

function parseReview(value) {
    if (!isReview(value)) {
        return failure(
            'Review does not satisfy its contract',
            'INVALID_REVIEW'
        );
    }

    return success(Object.freeze({ ...value }));
}

// ---------------------------------------------------------------------
// 6. Generic-style pagination
// ---------------------------------------------------------------------

/**
 * @template T
 * @param {readonly T[]} items
 * @param {number} page
 * @param {number} pageSize
 * @returns {{items:readonly T[],page:number,pageSize:number,total:number,pages:number}}
 */
function paginate(items, page, pageSize = 25) {
    if (!Array.isArray(items)) {
        throw new ContractError('Items must be an array', 'items');
    }

    if (!Number.isSafeInteger(page) || page < 1) {
        throw new ContractError('Page must be positive', 'page');
    }

    if (
        !Number.isSafeInteger(pageSize) ||
        pageSize < 1 ||
        pageSize > MAX_PAGE_SIZE
    ) {
        throw new ContractError('Invalid page size', 'pageSize');
    }

    const offset = (page - 1) * pageSize;

    if (!Number.isSafeInteger(offset)) {
        throw new ContractError('Pagination offset overflow', 'page');
    }

    return Object.freeze({
        items: Object.freeze(items.slice(offset, offset + pageSize)),
        page,
        pageSize,
        total: items.length,
        pages: Math.ceil(items.length / pageSize),
    });
}

// ---------------------------------------------------------------------
// 7. Event-driven typed contracts
// ---------------------------------------------------------------------

class ReviewEventBus extends EventEmitter {
    constructor() {
        super({ captureRejections: true });
        this.setMaxListeners(50);
    }

    publish(review) {
        if (!isReview(review)) {
            throw new ContractError('Invalid review event', 'review');
        }

        this.emit('review:submitted', Object.freeze({ ...review }));
    }
}

// ---------------------------------------------------------------------
// 8. Runtime policy engine
// ---------------------------------------------------------------------

class ReviewPolicy {
    constructor({ requiredApprovals, requireSuccessfulChecks }) {
        if (
            !Number.isSafeInteger(requiredApprovals) ||
            requiredApprovals < 0 ||
            requiredApprovals > 20
        ) {
            throw new ContractError(
                'Invalid approval requirement',
                'requiredApprovals'
            );
        }

        this.requiredApprovals = requiredApprovals;
        this.requireSuccessfulChecks = requireSuccessfulChecks;

        Object.freeze(this);
    }

    /**
     * @param {Review[]} reviews
     * @param {StatusCheck[]} checks
     */
    evaluate(reviews, checks) {
        const errors = [];

        if (!Array.isArray(reviews) || !reviews.every(isReview)) {
            throw new ContractError('Invalid review collection');
        }

        if (!Array.isArray(checks) || !checks.every(isStatusCheck)) {
            throw new ContractError('Invalid status check collection');
        }

        const approvedReviewers = new Set(
            reviews
                .filter(review => review.state === 'approved')
                .map(review => review.reviewerId)
        );

        const rejected = reviews.some(
            review => review.state === 'changes_requested'
        );

        if (approvedReviewers.size < this.requiredApprovals) {
            errors.push('Insufficient distinct approvals');
        }

        if (rejected) {
            errors.push('Changes have been requested');
        }

        if (this.requireSuccessfulChecks) {
            if (checks.length === 0) {
                errors.push('No required status checks were reported');
            }

            for (const check of checks) {
                if (check.status !== 'success') {
                    errors.push(
                        `Status check ${check.name} is ${check.status}`
                    );
                }
            }
        }

        return Object.freeze({
            eligible: errors.length === 0,
            errors: Object.freeze(errors),
            approvalCount: approvedReviewers.size,
        });
    }
}

// ---------------------------------------------------------------------
// 9. Asynchronous review service
// ---------------------------------------------------------------------

class ReviewService {
    constructor(store, eventBus) {
        this.store = store;
        this.eventBus = eventBus;
    }

    async submit(review) {
        const result = parseReview(review);

        if (!result.ok) {
            throw new ContractError(result.error, result.code);
        }

        const immutableReview = result.value;

        if (await this.store.find(immutableReview.id)) {
            throw new ContractError(
                'Review identifier already exists',
                'id'
            );
        }

        this.store.save(immutableReview.id, immutableReview);
        this.eventBus.publish(immutableReview);

        return immutableReview;
    }
}

// ---------------------------------------------------------------------
// 10. Type-like metadata using JSDoc-compatible schemas
// ---------------------------------------------------------------------

const schemas = Object.freeze({
    user: Object.freeze({
        id: 'positive-integer',
        username: 'non-empty-string',
        active: 'boolean',
    }),

    review: Object.freeze({
        id: 'positive-integer',
        reviewerId: 'positive-integer',
        state: [...REVIEW_STATES],
        comment: 'string',
        commitHash: '40-character-hexadecimal',
    }),
});

function inspectSchema(name) {
    if (!Object.hasOwn(schemas, name)) {
        throw new ContractError('Unknown schema', 'schema');
    }

    return schemas[name];
}

// ---------------------------------------------------------------------
// 11. Secure JSON file persistence
// ---------------------------------------------------------------------

async function writeJSON(filePath, value) {
    if (!isJSONValue(value)) {
        throw new ContractError('Invalid JSON value', 'value');
    }

    const resolved = path.resolve(filePath);
    const directory = path.dirname(resolved);

    await fs.mkdir(directory, { recursive: true });

    const temporary = path.join(
        directory,
        `.${path.basename(resolved)}.${randomUUID()}.tmp`
    );

    try {
        await fs.writeFile(
            temporary,
            JSON.stringify(value, null, 2),
            {
                encoding: 'utf8',
                flag: 'wx',
                mode: 0o600,
            }
        );

        await fs.rename(temporary, resolved);
    } catch (error) {
        await fs.rm(temporary, { force: true }).catch(() => {});
        throw error;
    }
}

async function readJSON(filePath) {
    const stat = await fs.stat(filePath);

    if (stat.size > 1_000_000) {
        throw new ContractError('JSON file exceeds size limit');
    }

    const parsed = JSON.parse(
        await fs.readFile(filePath, 'utf8')
    );

    if (!isJSONValue(parsed)) {
        throw new ContractError('Invalid JSON structure');
    }

    return parsed;
}

// ---------------------------------------------------------------------
// 12. Demonstration
// ---------------------------------------------------------------------

async function main() {
    console.log('\nADVANCED TYPE HINTS: JAVASCRIPT CONTRACT MODEL');

    const user = new UserAccount(101, 'reviewer_01');
    const repository = new Repository(
        501,
        'secure-platform',
        user.id,
        'testing'
    );

    assert.equal(isUser(user), true);
    assert.equal(repository.environment, 'testing');

    console.log('\n1. Domain contracts');
    console.log(user.toJSON(), repository);

    const store = new EntityStore();
    store.save(user.id, user);

    console.log('\n2. Generic-style repository');
    assert.equal((await store.find(101)).username, 'reviewer_01');

    const commitHash = 'a'.repeat(40);

    const review = Object.freeze({
        id: 700,
        reviewerId: user.id,
        state: 'approved',
        comment: 'Security validation completed',
        commitHash,
    });

    console.log('\n3. Runtime type guards');
    assert.equal(isReview(review), true);
    assert.equal(isReview({ id: 'invalid' }), false);
    assert.equal(parseReview(review).ok, true);

    console.log('\n4. Discriminated results');
    console.log(parseReview(review));
    console.log(parseReview({ id: -1 }));

    console.log('\n5. Pagination');
    const page = paginate([10, 20, 30, 40, 50], 2, 2);
    assert.deepEqual(page.items, [30, 40]);
    console.log(page);

    console.log('\n6. Event-driven contracts');
    const bus = new ReviewEventBus();
    let received = 0;

    bus.on('review:submitted', event => {
        assert.equal(isReview(event), true);
        received++;
    });

    const reviewService = new ReviewService(store, bus);

    await reviewService.submit({
        ...review,
        id: 701,
    });

    assert.equal(received, 1);

    console.log('\n7. Policy evaluation');

    const policy = new ReviewPolicy({
        requiredApprovals: 2,
        requireSuccessfulChecks: true,
    });

    const reviews = [
        review,
        { ...review, id: 702, reviewerId: 102 },
    ];

    const checks = [
        { name: 'unit-tests', status: 'success' },
        { name: 'security-scan', status: 'success' },
        { name: 'build', status: 'success' },
    ];

    const decision = policy.evaluate(reviews, checks);

    assert.equal(decision.eligible, true);
    console.log(decision);

    console.log('\n8. Failure policy');

    const blocked = policy.evaluate(
        [{ ...review, state: 'changes_requested' }],
        [{ name: 'unit-tests', status: 'failure' }]
    );

    assert.equal(blocked.eligible, false);
    console.log(blocked.errors);

    console.log('\n9. Schema reflection');
    console.log(inspectSchema('review'));

    console.log('\n10. JSON persistence');

    const outputPath = path.resolve('advanced_types_output.json');

    try {
        await writeJSON(outputPath, {
            repository: repository.name,
            review,
            decision,
        });

        const restored = await readJSON(outputPath);
        assert.equal(restored.repository, repository.name);

        console.log('JSON persistence verified');
    } finally {
        await fs.rm(outputPath, { force: true });
    }

    console.log('\nAll JavaScript assertions passed.');
}

main().catch(error => {
    console.error(`[${error.name}] ${error.message}`);
    process.exitCode = 1;
});
