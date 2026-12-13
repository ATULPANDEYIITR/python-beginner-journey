"use strict";

/*
 * Namespaces and Scope in Detail
 * Native Node.js implementation.
 *
 * Features:
 * - Independent namespaces.
 * - Nested lexical scopes.
 * - Variable declaration and shadowing.
 * - Lexical resolution.
 * - Assignment to nearest declaration.
 * - Namespace-qualified lookup.
 * - Interactive command interpreter.
 */

const readline = require("node:readline");

const IDENTIFIER = /^[A-Za-z_][A-Za-z0-9_]*$/;

class ScopeError extends Error {
    constructor(message) {
        super(message);
        this.name = "ScopeError";
    }
}

class Scope {
    constructor(id, parent = null) {
        this.id = id;
        this.parent = parent;
        this.variables = new Map();
    }

    resolve(name) {
        let current = this;

        while (current !== null) {
            if (current.variables.has(name)) {
                return current;
            }

            current = current.parent;
        }

        return null;
    }
}

class Namespace {
    constructor(name, rootId) {
        this.name = name;
        this.root = new Scope(rootId);
        this.current = this.root;
    }

    enter(id) {
        this.current = new Scope(id, this.current);
    }

    exit() {
        if (this.current.parent === null) {
            throw new ScopeError("Cannot exit the root scope.");
        }

        this.current = this.current.parent;
    }

    declare(name, value) {
        if (this.current.variables.has(name)) {
            throw new ScopeError(
                `Variable '${name}' already declared in this scope.`
            );
        }

        this.current.variables.set(name, value);
    }

    assign(name, value) {
        const target = this.current.resolve(name);

        if (target === null) {
            throw new ScopeError(`Variable '${name}' is not declared.`);
        }

        target.variables.set(name, value);
    }

    lookup(name) {
        const target = this.current.resolve(name);

        if (target === null) {
            throw new ScopeError(`Variable '${name}' not found.`);
        }

        return target.variables.get(name);
    }

    visibleVariables() {
        const result = new Map();
        let current = this.current;

        while (current !== null) {
            for (const [name, value] of current.variables) {
                if (!result.has(name)) {
                    result.set(name, value);
                }
            }

            current = current.parent;
        }

        return new Map([...result.entries()].sort(
            ([a], [b]) => a.localeCompare(b)
        ));
    }
}

class ScopeManager {
    constructor() {
        this.namespaces = new Map();
        this.activeNamespace = null;
        this.nextScopeId = 1;
    }

    static validateIdentifier(name) {
        if (!IDENTIFIER.test(name)) {
            throw new ScopeError(`Invalid identifier: '${name}'.`);
        }
    }

    createNamespace(name) {
        ScopeManager.validateIdentifier(name);

        if (!this.namespaces.has(name)) {
            this.namespaces.set(
                name,
                new Namespace(name, this.nextScopeId++)
            );
        }

        this.activeNamespace = name;
    }

    active() {
        if (this.activeNamespace === null) {
            throw new ScopeError(
                "Create or select a namespace first."
            );
        }

        return this.namespaces.get(this.activeNamespace);
    }

    enterScope() {
        this.active().enter(this.nextScopeId++);
    }

    exitScope() {
        this.active().exit();
    }

    declare(name, value) {
        ScopeManager.validateIdentifier(name);
        this.active().declare(name, value);
    }

    assign(name, value) {
        ScopeManager.validateIdentifier(name);
        this.active().assign(name, value);
    }

    lookup(reference) {
        if (reference.includes("::")) {
            const parts = reference.split("::");

            if (parts.length !== 2) {
                throw new ScopeError(
                    "Invalid qualified variable reference."
                );
            }

            const [namespaceName, variableName] = parts;

            ScopeManager.validateIdentifier(namespaceName);
            ScopeManager.validateIdentifier(variableName);

            const namespace = this.namespaces.get(namespaceName);

            if (!namespace) {
                throw new ScopeError(
                    `Namespace '${namespaceName}' does not exist.`
                );
            }

            const target = namespace.root.resolve(variableName);

            if (target === null) {
                throw new ScopeError(
                    `Variable '${reference}' not found.`
                );
            }

            return target.variables.get(variableName);
        }

        ScopeManager.validateIdentifier(reference);
        return this.active().lookup(reference);
    }

    show() {
        const namespace = this.active();

        console.log(
            `Namespace: ${namespace.name} | Scope ID: ${namespace.current.id}`
        );

        const variables = namespace.visibleVariables();

        if (variables.size === 0) {
            console.log("(No visible variables)");
            return;
        }

        for (const [name, value] of variables) {
            console.log(`${name} = ${value}`);
        }
    }

    execute(line) {
        const parts = line.trim().split(/\s+/);

        if (parts.length === 1 && parts[0] === "") {
            return true;
        }

        const command = parts[0].toLowerCase();

        try {
            switch (command) {
                case "namespace":
                    if (parts.length !== 2) {
                        throw new ScopeError("Usage: namespace NAME");
                    }

                    this.createNamespace(parts[1]);
                    console.log(`Active namespace: ${parts[1]}`);
                    break;

                case "enter":
                    if (parts.length !== 1) {
                        throw new ScopeError("Usage: enter");
                    }

                    this.enterScope();
                    console.log(
                        `Entered scope ${this.active().current.id}`
                    );
                    break;

                case "exit":
                    if (parts.length !== 1) {
                        throw new ScopeError("Usage: exit");
                    }

                    this.exitScope();
                    console.log(
                        `Returned to scope ${this.active().current.id}`
                    );
                    break;

                case "let":
                    if (parts.length !== 3) {
                        throw new ScopeError("Usage: let NAME VALUE");
                    }

                    this.declare(parts[1], parts[2]);
                    console.log(`Declared ${parts[1]}`);
                    break;

                case "set":
                    if (parts.length !== 3) {
                        throw new ScopeError("Usage: set NAME VALUE");
                    }

                    this.assign(parts[1], parts[2]);
                    console.log(`Updated ${parts[1]}`);
                    break;

                case "get":
                    if (parts.length !== 2) {
                        throw new ScopeError(
                            "Usage: get NAME or NAMESPACE::NAME"
                        );
                    }

                    console.log(this.lookup(parts[1]));
                    break;

                case "show":
                    if (parts.length !== 1) {
                        throw new ScopeError("Usage: show");
                    }

                    this.show();
                    break;

                case "help":
                    console.log(
                        "Commands:\n" +
                        "  namespace NAME\n" +
                        "  enter\n" +
                        "  exit\n" +
                        "  let NAME VALUE\n" +
                        "  set NAME VALUE\n" +
                        "  get NAME\n" +
                        "  get NAMESPACE::NAME\n" +
                        "  show\n" +
                        "  help\n" +
                        "  quit"
                    );
                    break;

                case "quit":
                case "exit!":
                    return false;

                default:
                    throw new ScopeError(
                        `Unknown command: ${command}`
                    );
            }
        } catch (error) {
            if (error instanceof ScopeError) {
                console.error(`Error: ${error.message}`);
            } else {
                console.error("Unexpected error:", error.message);
            }
        }

        return true;
    }
}

function runDemo() {
    const manager = new ScopeManager();

    manager.createNamespace("global");
    manager.declare("language", "JavaScript");
    manager.declare("version", "17");

    manager.enterScope();
    manager.declare("language", "Python");

    if (manager.lookup("language") !== "Python") {
        throw new Error("Shadowing test failed.");
    }

    manager.enterScope();
    manager.declare("language", "C++");

    if (manager.lookup("language") !== "C++") {
        throw new Error("Nested scope test failed.");
    }

    manager.exitScope();

    if (manager.lookup("language") !== "Python") {
        throw new Error("Parent scope restoration failed.");
    }

    manager.exitScope();

    if (manager.lookup("language") !== "JavaScript") {
        throw new Error("Root scope restoration failed.");
    }

    manager.createNamespace("database");
    manager.declare("language", "SQL");

    if (manager.lookup("language") !== "SQL") {
        throw new Error("Namespace isolation test failed.");
    }

    if (manager.lookup("global::language") !== "JavaScript") {
        throw new Error("Qualified lookup test failed.");
    }

    console.log("All demonstration assertions passed.");
}

function main() {
    if (process.argv.length === 3 && process.argv[2] === "--demo") {
        runDemo();
        return;
    }

    if (process.argv.length !== 2) {
        console.error("Usage: node namespaces_scope.js [--demo]");
        process.exitCode = 2;
        return;
    }

    const manager = new ScopeManager();

    console.log("Namespace and Lexical Scope Manager");
    console.log("Type 'help' for available commands.");
    console.log("Type 'quit' to terminate.");

    const terminal = readline.createInterface({
        input: process.stdin,
        output: process.stdout,
        terminal: true
    });

    function prompt() {
        terminal.question("> ", (line) => {
            if (!manager.execute(line)) {
                terminal.close();
                return;
            }

            prompt();
        });
    }

    prompt();
}

main();
