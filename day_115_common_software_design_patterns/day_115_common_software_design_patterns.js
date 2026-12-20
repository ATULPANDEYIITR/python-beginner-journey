"use strict";

/*
 * Day 115: Common design patterns in JavaScript.
 * Run: node day_115_common_software_design_patterns.js
 *
 * Strategy swaps algorithms, Factory centralises object creation, Observer
 * broadcasts events, and Adapter converts one interface to another.
 */

class NoDiscount {
    calculate(amount) { return 0; }
}
class MemberDiscount {
    calculate(amount) { return amount * 0.10; }
}
class SeasonalDiscount {
    calculate(amount) { return amount * 0.15; }
}

function createDiscount(name) {
    const factories = {
        none: () => new NoDiscount(),
        member: () => new MemberDiscount(),
        seasonal: () => new SeasonalDiscount()
    };
    const factory = factories[String(name).toLowerCase()];
    if (!factory) throw new Error("Unknown discount strategy: " + name);
    return factory();
}

class Invoice {
    constructor(subtotal, discountStrategy) {
        if (!Number.isFinite(subtotal) || subtotal < 0) {
            throw new RangeError("subtotal must be non-negative");
        }
        this.subtotal = subtotal;
        this.discountStrategy = discountStrategy;
    }
    total() {
        return Number((this.subtotal - this.discountStrategy.calculate(this.subtotal)).toFixed(2));
    }
}

class EventBus {
    constructor() { this.listeners = new Map(); }
    subscribe(eventName, callback) {
        if (!this.listeners.has(eventName)) this.listeners.set(eventName, new Set());
        this.listeners.get(eventName).add(callback);
        return () => this.listeners.get(eventName)?.delete(callback);
    }
    publish(eventName, payload) {
        for (const callback of this.listeners.get(eventName) ?? []) callback(payload);
    }
}

class LegacyNotifier {
    sendSms(phone, message) {
        console.log("LEGACY SMS to " + phone + ": " + message);
    }
}
class NotificationAdapter {
    constructor(legacyNotifier) { this.legacyNotifier = legacyNotifier; }
    send(recipient, message) {
        this.legacyNotifier.sendSms(recipient, message);
    }
}

function main() {
    const invoice = new Invoice(1000, createDiscount("member"));
    if (invoice.total() !== 900) throw new Error("incorrect invoice total");
    console.log("STRATEGY + FACTORY: invoice total =", invoice.total());

    const events = new EventBus();
    const received = [];
    events.subscribe("invoice.paid", event => received.push("email:" + event.id));
    events.subscribe("invoice.paid", event => received.push("audit:" + event.id));
    events.publish("invoice.paid", { id: "INV-001" });
    if (received.length !== 2) throw new Error("observer did not notify both listeners");
    console.log("OBSERVER:", received.join(", "));

    new NotificationAdapter(new LegacyNotifier())
        .send("+910000000000", "Invoice INV-001 paid");
    console.log("All Day 115 demonstrations passed.");
}

main();
