"use strict";

/*
 * Day 110: Unit testing with the built-in Node.js test runner.
 * Run: node --test day_110_unit_testing_with_unittest.js
 *
 * Python's unittest concepts map to isolated test cases, setup hooks,
 * assertions, and explicit expected-error checks in Node's test module.
 */

const test = require("node:test");
const assert = require("node:assert/strict");

class ShoppingCart {
    constructor() {
        this.items = new Map();
    }

    addItem(name, unitPrice, quantity = 1) {
        if (typeof name !== "string" || !name.trim()) {
            throw new TypeError("item name cannot be empty");
        }
        if (typeof unitPrice !== "number" || !Number.isFinite(unitPrice) || unitPrice < 0) {
            throw new TypeError("unit price must be a non-negative finite number");
        }
        if (!Number.isInteger(quantity) || quantity <= 0) {
            throw new TypeError("quantity must be a positive integer");
        }

        const existing = this.items.get(name);
        if (existing && existing.unitPrice !== unitPrice) {
            throw new RangeError("an item cannot have two unit prices");
        }
        this.items.set(name, {
            unitPrice,
            quantity: (existing?.quantity ?? 0) + quantity
        });
    }

    removeItem(name) {
        if (!this.items.delete(name)) throw new Error("item not found: " + name);
    }

    itemCount() {
        return [...this.items.values()].reduce((sum, item) => sum + item.quantity, 0);
    }

    subtotal() {
        const value = [...this.items.values()]
            .reduce((sum, item) => sum + item.unitPrice * item.quantity, 0);
        return Math.round((value + Number.EPSILON) * 100) / 100;
    }
}

function createFixture() {
    const cart = new ShoppingCart();
    cart.addItem("Notebook", 50, 2);
    return cart;
}

test("adding a new item updates count and subtotal", () => {
    const cart = createFixture();
    cart.addItem("Pen", 10, 3);
    assert.equal(cart.itemCount(), 5);
    assert.equal(cart.subtotal(), 130);
});

test("adding an existing item combines quantities", () => {
    const cart = createFixture();
    cart.addItem("Notebook", 50, 1);
    assert.equal(cart.itemCount(), 3);
    assert.equal(cart.subtotal(), 150);
});

test("removing an item clears its contribution", () => {
    const cart = createFixture();
    cart.removeItem("Notebook");
    assert.equal(cart.itemCount(), 0);
    assert.equal(cart.subtotal(), 0);
});

test("invalid values and unknown items are rejected", () => {
    const cart = createFixture();
    assert.throws(() => cart.addItem("", 10, 1), TypeError);
    assert.throws(() => cart.addItem("Book", -1, 1), TypeError);
    assert.throws(() => cart.addItem("Book", 10, 0), TypeError);
    assert.throws(() => cart.removeItem("Unknown"), /not found/);
});

test("a conflicting price does not change existing state", () => {
    const cart = createFixture();
    assert.throws(() => cart.addItem("Notebook", 55, 1), RangeError);
    assert.equal(cart.itemCount(), 2);
    assert.equal(cart.subtotal(), 100);
});
