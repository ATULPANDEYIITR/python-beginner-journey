"use strict";

/*
 * Day 108: Method lookup, prototype chains, and property descriptors.
 *
 * JavaScript uses a prototype chain and single class inheritance. It does not
 * implement Python's C3 MRO. Mixins can provide a practical way to combine
 * behaviours, while Object.defineProperty demonstrates property descriptors.
 */

class WorkflowBase {
    execute() {
        return ["base execution"];
    }
}

const auditMixin = {
    audit() {
        return "audit";
    }
};

const validationMixin = {
    validate() {
        return "validation complete";
    }
};

// JavaScript classes have single class inheritance. This example composes
// an additional behaviour into the class prototype instead of using Python's
// C3 MRO. The inherited base method is still reached through super().
class DataPipeline extends WorkflowBase {
    execute() {
        return ["pipeline", this.audit(), ...super.execute()];
    }
}
Object.assign(DataPipeline.prototype, auditMixin);

function createWallet(owner, initialBalance) {
    const wallet = { owner };
    let balance = 0;

    // A property descriptor controls how balance is read and written.
    Object.defineProperty(wallet, "balance", {
        enumerable: true,
        configurable: false,
        get() {
            return balance;
        },
        set(value) {
            if (typeof value !== "number" || !Number.isFinite(value)) {
                throw new TypeError("balance must be a finite number");
            }
            if (value <= 0) {
                throw new RangeError("balance must be greater than zero");
            }
            balance = value;
        }
    });

    wallet.balance = initialBalance;
    return wallet;
}

function main() {
    const pipeline = new DataPipeline();
    const wallet = createWallet("Asha", 2500);

    console.log("PROTOTYPE CHAIN");
    console.log(
        Object.getPrototypeOf(pipeline).constructor.name,
        "->",
        Object.getPrototypeOf(Object.getPrototypeOf(pipeline)).constructor.name
    );
    console.log("Pipeline:", pipeline.execute().join(" -> "));
    console.log("Mixin validation:", validationMixin.validate());

    console.log("\nPROPERTY DESCRIPTOR");
    console.log(wallet.owner + "'s balance:", wallet.balance);
    wallet.balance = 3200;
    console.log("Updated balance:", wallet.balance);

    try {
        wallet.balance = -1;
    } catch (error) {
        console.log("Rejected invalid balance:", error.message);
    }

    try {
        wallet.balance = "unknown";
    } catch (error) {
        console.log("Rejected wrong data type:", error.message);
    }

    const descriptor = Object.getOwnPropertyDescriptor(wallet, "balance");
    if (!descriptor.get || !descriptor.set || descriptor.configurable !== false) {
        throw new Error("Property descriptor configuration is incorrect.");
    }
    console.log("Getter/setter descriptor checks: PASS");
    console.log("\nAll Day 108 demonstrations passed.");
}

main();
