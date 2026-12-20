"use strict";

/*
 * Day 118: Threads and concurrent work in Node.js.
 * Run: node day_118_threads_processes_and_concurrent_programming.js
 *
 * Node's main JavaScript execution thread uses an event loop. Worker Threads
 * are useful for CPU-intensive JavaScript work. This example sends a numeric
 * workload to separate worker threads and collects their messages safely.
 */

const {
    Worker,
    isMainThread,
    parentPort,
    workerData
} = require("node:worker_threads");

function sumSquares(limit) {
    let total = 0;
    for (let number = 1; number <= limit; number++) total += number * number;
    return total;
}

if (!isMainThread) {
    // Worker branch: each worker has its own JavaScript execution context.
    parentPort.postMessage({
        limit: workerData.limit,
        result: sumSquares(workerData.limit)
    });
} else {
    function runWorker(limit) {
        return new Promise((resolve, reject) => {
            const worker = new Worker(__filename, { workerData: { limit } });
            worker.once("message", resolve);
            worker.once("error", reject);
            worker.once("exit", code => {
                if (code !== 0) reject(new Error("worker exited with code " + code));
            });
        });
    }

    async function main() {
        const limits = [10000, 12000, 14000];
        const results = await Promise.all(limits.map(runWorker));

        for (const item of results) {
            if (item.result !== sumSquares(item.limit)) {
                throw new Error("worker returned an incorrect result");
            }
            console.log("Worker completed:", item.limit, "->", item.result);
        }

        // I/O concurrency usually uses asynchronous APIs rather than a worker.
        const simulatedIo = await Promise.all([
            Promise.resolve("service-A"),
            Promise.resolve("service-B"),
            Promise.resolve("service-C")
        ]);
        console.log("Concurrent I/O responses:", simulatedIo.join(", "));
        console.log("All Day 118 concurrency checks passed.");
    }

    main().catch(error => {
        console.error("Concurrency failure:", error);
        process.exitCode = 1;
    });
}
