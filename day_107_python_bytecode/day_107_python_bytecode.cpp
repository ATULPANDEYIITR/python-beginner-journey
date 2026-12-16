#include <iostream>
#include <vector>
#include <string>
#include <stdexcept>
#include <algorithm>
#include <limits>

using namespace std;

/*
 * Educational Python-style bytecode virtual machine.
 * Implements a custom instruction set, not actual CPython bytecode.
 */

enum class Opcode {
    LOAD_CONST,
    BINARY_ADD,
    BINARY_MULTIPLY,
    PRINT,
    HALT
};

struct Instruction {
    Opcode opcode;
    long long operand = 0;
    bool hasOperand = false;
};

class BytecodeError : public runtime_error {
public:
    explicit BytecodeError(const string& message)
        : runtime_error(message) {}
};

class PythonBytecodeVM {
private:
    vector<Instruction> instructions;
    vector<long long> stack;
    vector<long long> output;
    size_t instructionPointer = 0;
    bool halted = false;

    static string opcodeName(Opcode opcode) {
        switch (opcode) {
            case Opcode::LOAD_CONST: return "LOAD_CONST";
            case Opcode::BINARY_ADD: return "BINARY_ADD";
            case Opcode::BINARY_MULTIPLY: return "BINARY_MULTIPLY";
            case Opcode::PRINT: return "PRINT";
            case Opcode::HALT: return "HALT";
        }
        throw BytecodeError("Invalid opcode.");
    }

    static long long checkedAdd(long long a, long long b) {
        if ((b > 0 && a > numeric_limits<long long>::max() - b) ||
            (b < 0 && a < numeric_limits<long long>::min() - b)) {
            throw BytecodeError("Integer addition overflow.");
        }
        return a + b;
    }

    static long long checkedMultiply(long long a, long long b) {
        __int128 result = static_cast<__int128>(a) * b;

        if (result > numeric_limits<long long>::max() ||
            result < numeric_limits<long long>::min()) {
            throw BytecodeError("Integer multiplication overflow.");
        }

        return static_cast<long long>(result);
    }

public:
    explicit PythonBytecodeVM(vector<Instruction> program)
        : instructions(std::move(program)) {}

    size_t validate() const {
        if (instructions.empty()) {
            throw BytecodeError("Bytecode cannot be empty.");
        }

        if (instructions.back().opcode != Opcode::HALT) {
            throw BytecodeError("Program must end with HALT.");
        }

        size_t haltCount = 0;
        size_t depth = 0;
        size_t maximumDepth = 0;

        for (size_t i = 0; i < instructions.size(); ++i) {
            const auto& instruction = instructions[i];

            if (instruction.opcode == Opcode::LOAD_CONST) {
                if (!instruction.hasOperand) {
                    throw BytecodeError(
                        "LOAD_CONST requires an operand."
                    );
                }
                ++depth;
            } else {
                if (instruction.hasOperand) {
                    throw BytecodeError(
                        opcodeName(instruction.opcode) +
                        " does not accept an operand."
                    );
                }

                switch (instruction.opcode) {
                    case Opcode::BINARY_ADD:
                    case Opcode::BINARY_MULTIPLY:
                        if (depth < 2) {
                            throw BytecodeError(
                                "Stack underflow at instruction " +
                                to_string(i)
                            );
                        }
                        --depth;
                        break;

                    case Opcode::PRINT:
                        if (depth < 1) {
                            throw BytecodeError(
                                "Stack underflow at instruction " +
                                to_string(i)
                            );
                        }
                        --depth;
                        break;

                    case Opcode::HALT:
                        ++haltCount;
                        if (depth != 0) {
                            throw BytecodeError(
                                "Stack must be empty at HALT."
                            );
                        }
                        break;

                    default:
                        break;
                }
            }

            maximumDepth = max(maximumDepth, depth);
        }

        if (haltCount != 1) {
            throw BytecodeError("Exactly one HALT is required.");
        }

        return maximumDepth;
    }

    void disassemble() const {
        cout << "\nBYTECODE DISASSEMBLY\n";
        cout << string(40, '-') << '\n';

        for (size_t i = 0; i < instructions.size(); ++i) {
            cout << i << "  "
                 << opcodeName(instructions[i].opcode);

            if (instructions[i].hasOperand) {
                cout << " " << instructions[i].operand;
            }

            cout << '\n';
        }
    }

    vector<long long> execute() {
        validate();

        stack.clear();
        output.clear();
        instructionPointer = 0;
        halted = false;

        while (instructionPointer < instructions.size()) {
            const Instruction& instruction =
                instructions[instructionPointer++];

            switch (instruction.opcode) {
                case Opcode::LOAD_CONST:
                    stack.push_back(instruction.operand);
                    break;

                case Opcode::BINARY_ADD: {
                    long long right = stack.back();
                    stack.pop_back();

                    long long left = stack.back();
                    stack.pop_back();

                    stack.push_back(checkedAdd(left, right));
                    break;
                }

                case Opcode::BINARY_MULTIPLY: {
                    long long right = stack.back();
                    stack.pop_back();

                    long long left = stack.back();
                    stack.pop_back();

                    stack.push_back(checkedMultiply(left, right));
                    break;
                }

                case Opcode::PRINT: {
                    long long value = stack.back();
                    stack.pop_back();

                    output.push_back(value);
                    cout << "OUTPUT: " << value << '\n';
                    break;
                }

                case Opcode::HALT:
                    halted = true;
                    return output;
            }
        }

        if (!halted) {
            throw BytecodeError("Execution terminated without HALT.");
        }

        return output;
    }
};

int main() {
    try {
        vector<Instruction> program = {
            {Opcode::LOAD_CONST, 7, true},
            {Opcode::LOAD_CONST, 5, true},
            {Opcode::BINARY_ADD, 0, false},
            {Opcode::LOAD_CONST, 3, true},
            {Opcode::BINARY_MULTIPLY, 0, false},
            {Opcode::PRINT, 0, false},
            {Opcode::HALT, 0, false}
        };

        PythonBytecodeVM vm(program);

        size_t maximumStack = vm.validate();

        cout << "Python-Style Bytecode Virtual Machine\n";
        cout << "Instructions: " << program.size() << '\n';
        cout << "Maximum stack depth: " << maximumStack << '\n';

        vm.disassemble();

        cout << "\nEXECUTION\n";

        vector<long long> result = vm.execute();

        if (result != vector<long long>{36}) {
            throw BytecodeError("Unexpected execution result.");
        }

        cout << "\nAll validation checks passed.\n";

    } catch (const exception& error) {
        cerr << "Execution error: " << error.what() << '\n';
        return 1;
    }

    return 0;
}
