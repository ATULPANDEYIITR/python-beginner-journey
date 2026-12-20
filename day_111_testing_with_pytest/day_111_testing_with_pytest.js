"use strict";

/*
 * Day 111: pytest concepts compared with Node's native test runner.
 * Run: node --test day_111_testing_with_pytest.js
 *
 * The tests use subtests through test() nesting, injected fake dependencies,
 * and temporary directories. pytest itself is Python-only.
 */

const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");

function normaliseUsername(value) {
    if (typeof value !== "string") throw new TypeError("username must be text");
    const cleaned = value.trim().toLowerCase();
    if (!cleaned) throw new RangeError("username cannot be empty");
    if (/\s/.test(cleaned)) throw new RangeError("username cannot contain whitespace");
    return cleaned;
}

function fetchDisplayName(fetcher, userId) {
    if (!Number.isInteger(userId) || userId <= 0) {
        throw new RangeError("userId must be positive");
    }
    const response = fetcher("/users/" + userId);
    const name = String(response.name ?? "").trim();
    if (!name) throw new Error("response did not contain a display name");
    return name;
}

test("username normalisation", async t => {
    const cases = [
        ["Asha", "asha"],
        ["  RAVI  ", "ravi"],
        ["Mira_21", "mira_21"]
    ];
    for (const [input, expected] of cases) {
        await t.test(input, () => assert.equal(normaliseUsername(input), expected));
    }
});

test("invalid usernames are rejected", async t => {
    for (const input of ["", "   ", "two words"]) {
        await t.test(JSON.stringify(input), () => {
            assert.throws(() => normaliseUsername(input), RangeError);
        });
    }
});

test("fake dependency avoids a real network request", () => {
    const calls = [];
    const fakeFetcher = endpoint => {
        calls.push(endpoint);
        return { name: " Asha Pandey " };
    };
    assert.equal(fetchDisplayName(fakeFetcher, 7), "Asha Pandey");
    assert.deepEqual(calls, ["/users/7"]);
});

test("temporary directory provides isolated file fixture", t => {
    const directory = fs.mkdtempSync(path.join(os.tmpdir(), "day111-"));
    t.after(() => fs.rmSync(directory, { recursive: true, force: true }));
    const file = path.join(directory, "greeting.txt");
    fs.writeFileSync(file, "Hello, tests!", "utf8");
    assert.equal(fs.readFileSync(file, "utf8"), "Hello, tests!");
});

test("invalid user id and missing display name are reported", () => {
    assert.throws(() => fetchDisplayName(() => ({ name: "Asha" }), 0), RangeError);
    assert.throws(() => fetchDisplayName(() => ({ name: " " }), 7), /display name/);
});
