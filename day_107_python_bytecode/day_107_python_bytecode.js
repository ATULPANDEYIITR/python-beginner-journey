"use strict";

/**
 * Educational Python-style bytecode virtual machine.
 * This is a custom instruction set, not actual CPython bytecode.
 */

class BytecodeError extends Error {}

class PythonBytecodeVM {
    static VALID_OPCODES = new Set([
        "LOAD_CONST",
        "BINARY_ADD",
        "BINARY_MULTIPLY",
        "PRINT",
        "HALT"
    ]);

    constructor(instructions) {
        this.instructions = instructions;
        this.stack = [];
        this.output = [];
        this.instructionPointer = 0;
        this.halted = false;
    }

    validate() {
        if (!Array.isArray(this.instructions) ||
            this.instructions.length === 0) {
            throw new BytecodeError("Bytecode must be a non-empty array.");
        }

        if (this.instructions[this.instructions.length - 1].opcode !== "HALT") {
            throw new BytecodeError("Program must end with HALT.");
        }

        let haltCount = 0;
        let depth = 0;
        let maximumDepth = 0;

        this.instructions.forEach((instruction, index) => {
            if (!instruction || typeof instruction !== "object") {
                throw new BytecodeError(`Invalid instruction at ${index}.`);
            }

            const { opcode, operand } = instruction;

            if (!PythonBytecodeVM.VALID_OPCODES.has(opcode)) {
                throw new BytecodeError(`Unknown opcode at ${index}: ${opcode}`);
            }

            if (opcode === "LOAD_CONST") {
                if (!Number.isSafeInteger(operand)) {
                    throw new BytecodeError(
                        `LOAD_CONST at ${index} requires a safe integer.`
                    );
                }
                depth++;
            } else {
                if (operand !== undefined && operand !== null) {
                    throw new BytecodeError(
                        `${opcode} does not accept an operand.`
                    );
                }

                switch (opcode) {
                    case "BINARY_ADD":
                    case "BINARY_MULTIPLY":
                        if (depth < 2) {
                            throw new BytecodeError(
                                `Stack underflow at instruction ${index}.`
                            );
                        }
                        depth--;
                        break;

                    case "PRINT":
                        if (depth < 1) {
                            throw new BytecodeError(
                                `Stack underflow at instruction ${index}.`
                            );
                        }
                        depth--;
                        break;

                    case "HALT":
                        haltCount++;
                        if (depth !== 0) {
                            throw new BytecodeError(
                                "Stack must be empty at HALT."
                            );
                        }
                        break;
                }
            }

            maximumDepth = Math.max(maximumDepth, depth);
        });

        if (haltCount !== 1) {
            throw new BytecodeError("Exactly one HALT is required.");
        }

        return maximumDepth;
    }

    disassemble() {
        console.log("\nBYTECODE DISASSEMBLY");
        console.log("-".repeat(40));

        this.instructions.forEach((instruction, index) => {
            const operand = instruction.operand !== undefined
                ? ` ${instruction.operand}`
                : "";

            console.log(
                `${String(index).padStart(4, "0")}  ${instruction.opcode}${operand}`
            );
        });
    }

    execute() {
        this.validate();

        this.stack = [];
        this.output = [];
        this.instructionPointer = 0;
        this.halted = false;

        while (this.instructionPointer < this.instructions.length) {
            const instruction =
                this.instructions[this.instructionPointer++];

            switch (instruction.opcode) {
                case "LOAD_CONST":
                    this.stack.push(instruction.operand);
                    break;

                case "BINARY_ADD": {
                    const right = this.stack.pop();
                    const left = this.stack.pop();
                    this.stack.push(left + right);
                    break;
                }

                case "BINARY_MULTIPLY": {
                    const right = this.stack.pop();
                    const left = this.stack.pop();
                    this.stack.push(left * right);
                    break;
                }

                case "PRINT": {
                    const value = this.stack.pop();
                    this.output.push(value);
                    console.log(`OUTPUT: ${value}`);
                    break;
                }

                case "HALT":
                    this.halted = true;
                    return this.output;

                default:
                    throw new BytecodeError("Unexpected opcode.");
            }
        }

        if (!this.halted) {
            throw new BytecodeError("Execution terminated without HALT.");
        }

        return this.output;
    }
}

function main() {
    const program = [
        { opcode: "LOAD_CONST", operand: 7 },
        { opcode: "LOAD_CONST", operand: 5 },
        { opcode: "BINARY_ADD" },
        { opcode: "LOAD_CONST", operand: 3 },
        { opcode: "BINARY_MULTIPLY" },
        { opcode: "PRINT" },
        { opcode: "HALT" }
    ];

    try {
        const vm = new PythonBytecodeVM(program);
        const maximumStack = vm.validate();

        console.log("Python-Style Bytecode Virtual Machine");
        console.log(`Instructions: ${program.length}`);
        console.log(`Maximum stack depth: ${maximumStack}`);

        vm.disassemble();

        console.log("\nEXECUTION");

        const result = vm.execute();

        if (JSON.stringify(result) !== JSON.stringify([36])) {
            throw new BytecodeError("Unexpected execution result.");
        }

        console.log("\nAll validation checks passed.");
    } catch (error) {
        console.error(`Execution error: ${error.message}`);
        process.exitCode = 1;
    }
}

main();
