"use strict";

/*
 * Day 109: Introduction to testing.
 * Run: node day_109_introduction_to_testing.js
 *
 * A test arranges inputs, performs an action, and asserts an expected result.
 * The built-in assert module makes this example independent of npm packages.
 */

const assert = require("node:assert/strict");

function calculateAverage(values) {
    if (!Array.isArray(values) || values.length === 0) {
        throw new TypeError("values must be a non-empty array");
    }
    if (!values.every(value => typeof value === "number" && Number.isFinite(value))) {
        throw new TypeError("every value must be a finite number");
    }
    return values.reduce((sum, value) => sum + value, 0) / values.length;
}

function classifyScore(score) {
    if (!Number.isInteger(score)) {
        throw new TypeError("score must be an integer");
    }
    if (score < 0 || score > 100) {
        throw new RangeError("score must be between 0 and 100");
    }
    if (score >= 90) return "excellent";
    if (score >= 60) return "pass";
    return "needs improvement";
}

const tests = [
    {
        name: "average happy path",
        run() {
            // Arrange
            const values = [10, 20, 30];
            // Act
            const actual = calculateAverage(values);
            // Assert
            assert.equal(actual, 20);
        }
    },
    {
        name: "average rejects empty data",
        run() {
            assert.throws(() => calculateAverage([]), /non-empty/);
        }
    },
    {
        name: "boundary values around pass mark",
        run() {
            assert.equal(classifyScore(59), "needs improvement");
            assert.equal(classifyScore(60), "pass");
            assert.equal(classifyScore(89), "pass");
            assert.equal(classifyScore(90), "excellent");
            assert.equal(classifyScore(100), "excellent");
        }
    },
    {
        name: "invalid scores are rejected",
        run() {
            assert.throws(() => classifyScore(-1), RangeError);
            assert.throws(() => classifyScore(101), RangeError);
            assert.throws(() => classifyScore(60.5), TypeError);
        }
    }
];

let passed = 0;
let failed = 0;

for (const test of tests) {
    try {
        test.run();
        passed += 1;
        console.log("PASS:", test.name);
    } catch (error) {
        failed += 1;
        console.error("FAIL:", test.name, "-", error.message);
    }
}

console.log("\nSummary:", passed, "passed,", failed, "failed");
if (failed > 0) process.exitCode = 1;
