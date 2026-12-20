"use strict";

/*
 * Day 112: Mocking, debugging, and logging.
 * Run: node day_112_mocking_debugging_and_logging.js
 * Debug interactively: node inspect day_112_mocking_debugging_and_logging.js
 *
 * Dependency injection makes the service testable without a real database.
 * A fake repository records calls and simulates both normal and failure cases.
 */

const assert = require("node:assert/strict");

function createLogger() {
    return {
        debug: (...values) => console.debug("[DEBUG]", ...values),
        info: (...values) => console.info("[INFO]", ...values),
        warn: (...values) => console.warn("[WARN]", ...values),
        error: (...values) => console.error("[ERROR]", ...values)
    };
}

function reserveStock(repository, sku, quantity, logger) {
    if (typeof sku !== "string" || !sku.trim()) {
        throw new TypeError("SKU cannot be empty");
    }
    if (!Number.isInteger(quantity) || quantity <= 0) {
        throw new RangeError("quantity must be a positive integer");
    }

    logger.debug("Checking stock for", sku);
    const available = repository.available(sku);
    if (!Number.isInteger(available) || available < 0) {
        throw new Error("repository returned an invalid stock count");
    }
    if (available < quantity) {
        logger.info("Insufficient stock for", sku);
        return false;
    }

    logger.info("Reservation accepted for", sku, "quantity", quantity);
    return true;
}

function createFakeRepository(initialStock) {
    const calls = [];
    return {
        calls,
        available(sku) {
            calls.push(sku);
            if (initialStock instanceof Error) throw initialStock;
            return initialStock;
        }
    };
}

function main() {
    const logger = createLogger();

    const availableRepository = createFakeRepository(8);
    assert.equal(reserveStock(availableRepository, "BOOK-01", 3, logger), true);
    assert.deepEqual(availableRepository.calls, ["BOOK-01"]);

    const lowStockRepository = createFakeRepository(2);
    assert.equal(reserveStock(lowStockRepository, "BOOK-01", 3, logger), false);

    const failingRepository = createFakeRepository(new Error("simulated connection failure"));
    assert.throws(
        () => reserveStock(failingRepository, "BOOK-01", 1, logger),
        /simulated connection failure/
    );

    assert.throws(
        () => reserveStock(availableRepository, "", 1, logger),
        /SKU cannot be empty/
    );

    // During a debugging session, set a breakpoint on the next statement.
    // Avoid logging credentials, access tokens, personal data, or full secrets.
    logger.debug("Captured repository calls:", availableRepository.calls.length);
    console.log("All Day 112 checks passed.");
}

main();
