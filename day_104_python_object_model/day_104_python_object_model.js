"use strict";

/*
 * JavaScript Object Model Demonstration
 *
 * Demonstrates:
 * - Objects and prototypes
 * - Constructors and classes
 * - Identity and equality
 * - Inheritance
 * - Getters and setters
 * - Property descriptors
 * - Symbols
 * - Static methods
 * - Reflection
 * - Object composition
 */

class ValidationError extends Error {
    constructor(message) {
        super(message);
        this.name = "ValidationError";
    }
}

class Entity {
    static category = "entity";

    constructor(name) {
        if (typeof name !== "string" || name.trim().length === 0) {
            throw new ValidationError("Name must be a non-empty string.");
        }

        this.name = name.trim();
    }

    describe() {
        return `${this.constructor.category}: ${this.name}`;
    }

    toString() {
        return this.describe();
    }

    equals(other) {
        return (
            other instanceof Entity &&
            other.constructor === this.constructor &&
            other.name === this.name
        );
    }

    static isEntity(value) {
        return value instanceof Entity;
    }
}

class Product extends Entity {
    static category = "product";

    #price;

    constructor(name, price) {
        super(name);
        this.price = price;
    }

    get price() {
        return this.#price;
    }

    set price(value) {
        if (
            typeof value !== "number" ||
            !Number.isFinite(value) ||
            value <= 0
        ) {
            throw new ValidationError("Price must be a positive finite number.");
        }

        this.#price = value;
    }

    get formattedPrice() {
        return `INR ${this.#price.toFixed(2)}`;
    }

    describe() {
        return `${super.describe()}, price=${this.formattedPrice}`;
    }

    add(other) {
        if (!(other instanceof Product)) {
            throw new TypeError("Expected another Product.");
        }

        return this.price + other.price;
    }

    compare(other) {
        if (!(other instanceof Product)) {
            throw new TypeError("Expected another Product.");
        }

        return this.price - other.price;
    }

    static fromObject(data) {
        if (
            data === null ||
            typeof data !== "object" ||
            Array.isArray(data)
        ) {
            throw new ValidationError("Expected a product object.");
        }

        const keys = Object.keys(data).sort();

        if (
            keys.length !== 2 ||
            keys[0] !== "name" ||
            keys[1] !== "price"
        ) {
            throw new ValidationError("Expected exactly name and price.");
        }

        return new Product(data.name, data.price);
    }

    static currency() {
        return "INR";
    }
}

class DiscountedProduct extends Product {
    static category = "discounted_product";

    constructor(name, price, discountPercent) {
        super(name, price);

        if (
            typeof discountPercent !== "number" ||
            !Number.isFinite(discountPercent) ||
            discountPercent < 0 ||
            discountPercent > 100
        ) {
            throw new ValidationError("Invalid discount percentage.");
        }

        this.discountPercent = discountPercent;
    }

    get finalPrice() {
        return this.price * (1 - this.discountPercent / 100);
    }

    describe() {
        return (
            `${super.describe()}, ` +
            `discount=${this.discountPercent}%, ` +
            `final=${this.finalPrice.toFixed(2)}`
        );
    }
}

function demonstrateObjectModel() {
    console.log("JAVASCRIPT OBJECT MODEL");
    console.log("=".repeat(55));

    const laptop = new Product("Laptop", 75000);
    const phone = new Product("Phone", 30000);
    const duplicate = new Product("Laptop", 75000);

    console.log("\n1. Objects and instances");
    console.log("Instance:", laptop.describe());
    console.log("Type:", typeof laptop);
    console.log("Constructor:", laptop.constructor.name);

    console.log("\n2. Identity and equality");
    console.log("Same reference:", laptop === duplicate);
    console.log("Logical equality:", laptop.equals(duplicate));
    console.log("Same object reference:", laptop === laptop);

    console.log("\n3. Prototype chain");
    console.log(
        "Product prototype:",
        Object.getPrototypeOf(laptop) === Product.prototype
    );
    console.log(
        "Entity prototype:",
        Object.getPrototypeOf(Product.prototype) === Entity.prototype
    );
    console.log(
        "Prototype chain:",
        laptop instanceof Product,
        laptop instanceof Entity
    );

    console.log("\n4. Inheritance");
    const discounted = new DiscountedProduct("Monitor", 20000, 10);
    console.log(discounted.describe());
    console.log("Final price:", discounted.finalPrice);

    console.log("\n5. Encapsulation");
    console.log("Private price:", laptop.price);
    console.log("Formatted price:", laptop.formattedPrice);

    try {
        laptop.price = -100;
    } catch (error) {
        console.log("Validation:", error.message);
    }

    console.log("\n6. Operator-like methods");
    console.log("Combined price:", laptop.add(phone));
    console.log("Price difference:", laptop.compare(phone));

    console.log("\n7. Static methods");
    console.log("Currency:", Product.currency());
    console.log("Entity check:", Entity.isEntity(laptop));

    console.log("\n8. Property descriptors");
    Object.defineProperty(laptop, "serialNumber", {
        value: "PRD-001",
        writable: false,
        enumerable: true,
        configurable: false
    });

    console.log("Serial:", laptop.serialNumber);
    console.log(
        "Descriptor:",
        Object.getOwnPropertyDescriptor(laptop, "serialNumber")
    );

    console.log("\n9. Symbols");
    const internalId = Symbol("internalId");
    laptop[internalId] = 101;
    console.log("Symbol property:", laptop[internalId]);
    console.log("Enumerable string keys:", Object.keys(laptop));

    console.log("\n10. Reflection");
    console.log("Own properties:", Reflect.ownKeys(laptop));
    console.log("Prototype:", Object.getPrototypeOf(laptop));
    console.log("Has price:", "price" in laptop);

    console.log("\n11. Object factory");
    const tablet = Product.fromObject({
        name: "Tablet",
        price: 25000
    });
    console.log(tablet.describe());

    console.log("\n12. Object composition");
    const inventory = {
        owner: "Warehouse A",
        products: [laptop, phone],
        totalValue() {
            return this.products.reduce(
                (total, product) => total + product.price,
                0
            );
        }
    };

    console.log("Inventory value:", inventory.totalValue());
}

function main() {
    try {
        demonstrateObjectModel();
    } catch (error) {
        console.error(`${error.name}: ${error.message}`);
        process.exitCode = 1;
    }
}

main();
