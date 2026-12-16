#!/usr/bin/env python3
"""Educational Python-style bytecode assembler, validator, and virtual machine.

This implements a small educational instruction set. It is not a replacement
for CPython's internal bytecode interpreter.
"""

from dataclasses import dataclass
from typing import Union


@dataclass(frozen=True)
class Instruction:
    opcode: str
    operand: Union[int, None] = None


class BytecodeError(Exception):
    """Raised when bytecode is invalid or execution fails."""


class PythonBytecodeVM:
    VALID_OPCODES = {
        "LOAD_CONST",
        "BINARY_ADD",
        "BINARY_MULTIPLY",
        "PRINT",
        "HALT",
    }

    def __init__(self, instructions):
        self.instructions = instructions
        self.stack = []
        self.output = []
        self.instruction_pointer = 0
        self.halted = False

    def validate(self):
        if not isinstance(self.instructions, list) or not self.instructions:
            raise BytecodeError("Bytecode must be a non-empty list.")

        if self.instructions[-1].opcode != "HALT":
            raise BytecodeError("Program must end with HALT.")

        if sum(i.opcode == "HALT" for i in self.instructions) != 1:
            raise BytecodeError("Exactly one HALT instruction is required.")

        for index, instruction in enumerate(self.instructions):
            if not isinstance(instruction, Instruction):
                raise BytecodeError(f"Invalid instruction at position {index}.")

            if instruction.opcode not in self.VALID_OPCODES:
                raise BytecodeError(
                    f"Unknown opcode at position {index}: {instruction.opcode}"
                )

            if instruction.opcode == "LOAD_CONST":
                if type(instruction.operand) is not int:
                    raise BytecodeError(
                        f"LOAD_CONST at position {index} requires an integer."
                    )
            elif instruction.operand is not None:
                raise BytecodeError(
                    f"{instruction.opcode} does not accept an operand."
                )

        # Static stack-depth verification.
        depth = 0
        maximum_depth = 0

        for index, instruction in enumerate(self.instructions):
            opcode = instruction.opcode

            if opcode == "LOAD_CONST":
                depth += 1
            elif opcode in ("BINARY_ADD", "BINARY_MULTIPLY"):
                if depth < 2:
                    raise BytecodeError(
                        f"Stack underflow possible at instruction {index}."
                    )
                depth -= 1
            elif opcode == "PRINT":
                if depth < 1:
                    raise BytecodeError(
                        f"Stack underflow possible at instruction {index}."
                    )
                depth -= 1
            elif opcode == "HALT":
                if depth != 0:
                    raise BytecodeError(
                        "Stack must be empty when HALT is executed."
                    )

            maximum_depth = max(maximum_depth, depth)

        return maximum_depth

    def disassemble(self):
        print("\nBYTECODE DISASSEMBLY")
        print("-" * 40)

        for index, instruction in enumerate(self.instructions):
            operand = (
                f" {instruction.operand}"
                if instruction.operand is not None
                else ""
            )
            print(f"{index:04d}  {instruction.opcode}{operand}")

    def execute(self):
        self.validate()

        self.stack.clear()
        self.output.clear()
        self.instruction_pointer = 0
        self.halted = False

        while self.instruction_pointer < len(self.instructions):
            instruction = self.instructions[self.instruction_pointer]
            self.instruction_pointer += 1
            opcode = instruction.opcode

            if opcode == "LOAD_CONST":
                self.stack.append(instruction.operand)

            elif opcode == "BINARY_ADD":
                right = self.stack.pop()
                left = self.stack.pop()
                self.stack.append(left + right)

            elif opcode == "BINARY_MULTIPLY":
                right = self.stack.pop()
                left = self.stack.pop()
                self.stack.append(left * right)

            elif opcode == "PRINT":
                value = self.stack.pop()
                self.output.append(value)
                print(f"OUTPUT: {value}")

            elif opcode == "HALT":
                self.halted = True
                break

        if not self.halted:
            raise BytecodeError("Execution terminated without HALT.")

        return self.output


def main():
    program = [
        Instruction("LOAD_CONST", 7),
        Instruction("LOAD_CONST", 5),
        Instruction("BINARY_ADD"),
        Instruction("LOAD_CONST", 3),
        Instruction("BINARY_MULTIPLY"),
        Instruction("PRINT"),
        Instruction("HALT"),
    ]

    vm = PythonBytecodeVM(program)

    try:
        maximum_stack = vm.validate()
        print("Python-Style Bytecode Virtual Machine")
        print(f"Instructions: {len(program)}")
        print(f"Maximum stack depth: {maximum_stack}")

        vm.disassemble()
        print("\nEXECUTION")
        result = vm.execute()

        assert result == [36]
        print("\nAll validation checks passed.")

    except (BytecodeError, AssertionError) as error:
        print(f"Execution error: {error}")
        raise SystemExit(1)


if __name__ == "__main__":
    main()
