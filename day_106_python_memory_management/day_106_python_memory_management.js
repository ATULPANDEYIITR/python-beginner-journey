"use strict";

/**
 * JavaScript Memory Management Simulator
 *
 * Demonstrates heap allocation, references, roots,
 * and mark-and-sweep garbage collection.
 *
 * Runtime: Node.js 18+
 */

class MemoryManager {
    constructor(maxObjects = 100000, maxMemory = 1000000000) {
        if (
            !Number.isSafeInteger(maxObjects) ||
            !Number.isSafeInteger(maxMemory) ||
            maxObjects <= 0 ||
            maxMemory <= 0
        ) {
            throw new Error("Memory limits must be positive safe integers.");
        }

        this.heap = new Map();
        this.roots = new Set();
        this.maxObjects = maxObjects;
        this.maxMemory = maxMemory;
        this.allocatedBytes = 0;
        this.totalAllocations = 0;
        this.totalCollections = 0;
    }

    validateId(id) {
        if (
            typeof id !== "string" ||
            id.length === 0 ||
            id.length > 128 ||
            !/^[a-zA-Z0-9_-]+$/.test(id)
        ) {
            throw new Error("Invalid object identifier.");
        }
    }

    requireObject(id) {
        this.validateId(id);

        if (!this.heap.has(id)) {
            throw new Error(`Unknown object: ${id}`);
        }
    }

    allocate(id, size) {
        this.validateId(id);

        if (this.heap.has(id)) {
            throw new Error(`Object already exists: ${id}`);
        }

        if (!Number.isSafeInteger(size) || size <= 0) {
            throw new Error("Allocation size must be a positive safe integer.");
        }

        if (size > this.maxMemory - this.allocatedBytes) {
            throw new Error("Heap memory limit exceeded.");
        }

        if (this.heap.size >= this.maxObjects) {
            throw new Error("Maximum object count exceeded.");
        }

        this.heap.set(id, {
            id,
            size,
            references: new Set()
        });

        this.allocatedBytes += size;
        this.totalAllocations++;

        console.log(`Allocated ${id}: ${size} bytes`);
    }

    addRoot(id) {
        this.requireObject(id);
        this.roots.add(id);
        console.log(`Root registered: ${id}`);
    }

    removeRoot(id) {
        if (!this.roots.has(id)) {
            throw new Error("Object is not a registered root.");
        }

        this.roots.delete(id);
        console.log(`Root removed: ${id}`);
    }

    link(source, target) {
        this.requireObject(source);
        this.requireObject(target);

        this.heap.get(source).references.add(target);

        console.log(`Reference created: ${source} -> ${target}`);
    }

    unlink(source, target) {
        this.requireObject(source);

        const references = this.heap.get(source).references;

        if (!references.has(target)) {
            throw new Error("Reference does not exist.");
        }

        references.delete(target);
        console.log(`Reference removed: ${source} -> ${target}`);
    }

    collect() {
        // Mark phase: Find all objects reachable from roots.
        const reachable = new Set();
        const stack = [...this.roots];

        while (stack.length > 0) {
            const current = stack.pop();

            if (reachable.has(current)) {
                continue;
            }

            reachable.add(current);

            for (const target of this.heap.get(current).references) {
                if (!reachable.has(target)) {
                    stack.push(target);
                }
            }
        }

        // Sweep phase: Remove unreachable objects.
        const garbage = [];

        for (const [id, object] of this.heap) {
            if (!reachable.has(id)) {
                garbage.push(id);
                this.allocatedBytes -= object.size;
                this.heap.delete(id);
            }
        }

        this.totalCollections++;

        console.log(
            `GC completed: ${garbage.length} objects removed, ` +
            `${garbage.reduce((sum, id) => sum, 0) >= 0
                ? this.allocatedBytes >= 0
                    ? "memory accounting valid"
                    : "memory accounting error"
                : ""}`
        );

        if (garbage.length > 0) {
            console.log(`Collected: ${garbage.join(", ")}`);
        }

        return garbage;
    }

    stats() {
        console.log("\n--- Memory Statistics ---");
        console.log(`Heap objects:       ${this.heap.size}`);
        console.log(`Root references:    ${this.roots.size}`);
        console.log(`Allocated memory:   ${this.allocatedBytes} bytes`);
        console.log(`Total allocations:  ${this.totalAllocations}`);
        console.log(`GC executions:      ${this.totalCollections}`);
        console.log(`Maximum objects:    ${this.maxObjects}`);
        console.log(`Maximum memory:     ${this.maxMemory} bytes`);
        console.log("-------------------------\n");
    }
}

function runCommand(manager, parts) {
    if (parts.length === 0) return true;

    const command = parts[0].toUpperCase();

    try {
        switch (command) {
            case "ALLOC":
                if (parts.length !== 3) throw new Error("Usage: ALLOC id size");
                if (!/^\d+$/.test(parts[2])) throw new Error("Invalid size.");
                manager.allocate(parts[1], Number(parts[2]));
                break;

            case "ROOT":
                if (parts.length !== 2) throw new Error("Usage: ROOT id");
                manager.addRoot(parts[1]);
                break;

            case "UNROOT":
                if (parts.length !== 2) throw new Error("Usage: UNROOT id");
                manager.removeRoot(parts[1]);
                break;

            case "LINK":
                if (parts.length !== 3) throw new Error("Usage: LINK source target");
                manager.link(parts[1], parts[2]);
                break;

            case "UNLINK":
                if (parts.length !== 3) throw new Error("Usage: UNLINK source target");
                manager.unlink(parts[1], parts[2]);
                break;

            case "GC":
                if (parts.length !== 1) throw new Error("Usage: GC");
                manager.collect();
                break;

            case "STATS":
                if (parts.length !== 1) throw new Error("Usage: STATS");
                manager.stats();
                break;

            case "QUIT":
                return false;

            default:
                throw new Error("Unknown command.");
        }
    } catch (error) {
        console.error(`Error: ${error.message}`);
    }

    return true;
}

function main() {
    const readline = require("node:readline");

    const manager = new MemoryManager();

    const rl = readline.createInterface({
        input: process.stdin,
        output: process.stdout,
        terminal: true
    });

    console.log("JavaScript Memory Management Simulator");
    console.log("Commands: ALLOC, ROOT, UNROOT, LINK, UNLINK, GC, STATS, QUIT");

    rl.setPrompt("memory> ");
    rl.prompt();

    rl.on("line", (line) => {
        const parts = line.trim().split(/\s+/).filter(Boolean);

        if (!runCommand(manager, parts)) {
            rl.close();
            return;
        }

        rl.prompt();
    });

    rl.on("close", () => {
        console.log("Memory manager terminated.");
    });
}

if (require.main === module) {
    main();
}

module.exports = { MemoryManager };
