"use strict";

/*
 * Day 119: Asynchronous programming in JavaScript.
 * Run: node day_119_asynchronous_python_with_asyncio.js
 *
 * JavaScript uses Promises and async/await. Promise.all waits for all
 * successful operations, while Promise.allSettled collects both successes
 * and failures. A timeout can be represented with AbortSignal.
 */

const assert = require("node:assert/strict");
const { setTimeout: delay } = require("node:timers/promises");

async function fetchItem(itemId, signal) {
    await delay(20, undefined, { signal });
    return {
        id: itemId,
        name: "item-" + itemId,
        source: "local asynchronous fixture"
    };
}

async function fetchBatch(itemIds) {
    const controller = new AbortController();
    const tasks = itemIds.map(id => fetchItem(id, controller.signal));
    return Promise.all(tasks);
}

async function slowOperation(signal) {
    await delay(200, undefined, { signal });
    return "finished";
}

async function main() {
    console.log("CONCURRENT ASYNC REQUESTS");
    const items = await fetchBatch([1, 2, 3, 4, 5]);
    for (const item of items) console.log(item);
    assert.deepEqual(items.map(item => item.id), [1, 2, 3, 4, 5]);

    console.log("\nTIMEOUT HANDLING");
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 20);
    try {
        await slowOperation(controller.signal);
        throw new Error("slow operation should have timed out");
    } catch (error) {
        if (error.name !== "AbortError") throw error;
        console.log("Slow operation timed out and was aborted.");
    } finally {
        clearTimeout(timeout);
    }

    const settled = await Promise.allSettled([
        Promise.resolve("alpha"),
        Promise.reject(new Error("expected demonstration failure"))
    ]);
    assert.equal(settled[0].status, "fulfilled");
    assert.equal(settled[1].status, "rejected");
    console.log("allSettled outcomes:", settled.map(item => item.status));
    console.log("All Day 119 async checks passed.");
}

main().catch(error => {
    console.error("Async demonstration failed:", error);
    process.exitCode = 1;
});
