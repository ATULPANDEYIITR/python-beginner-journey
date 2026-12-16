import java.util.ArrayList;
import java.util.List;

/**
 * Educational Python-style bytecode virtual machine.
 * This is a custom instruction set, not actual CPython bytecode.
 */
public class PythonBytecodeVM {

    enum Opcode {
        LOAD_CONST,
        BINARY_ADD,
        BINARY_MULTIPLY,
        PRINT,
        HALT
    }

    static class Instruction {
        final Opcode opcode;
        final Long operand;

        Instruction(Opcode opcode, Long operand) {
            this.opcode = opcode;
            this.operand = operand;
        }

        static Instruction of(Opcode opcode) {
            return new Instruction(opcode, null);
        }

        static Instruction load(long value) {
            return new Instruction(Opcode.LOAD_CONST, value);
        }
    }

    static class BytecodeException extends RuntimeException {
        BytecodeException(String message) {
            super(message);
        }
    }

    private final List<Instruction> instructions;
    private final List<Long> stack = new ArrayList<>();
    private final List<Long> output = new ArrayList<>();

    private int instructionPointer = 0;
    private boolean halted = false;

    PythonBytecodeVM(List<Instruction> instructions) {
        this.instructions = List.copyOf(instructions);
    }

    int validate() {
        if (instructions.isEmpty()) {
            throw new BytecodeException("Bytecode cannot be empty.");
        }

        if (instructions.get(instructions.size() - 1).opcode != Opcode.HALT) {
            throw new BytecodeException("Program must end with HALT.");
        }

        int haltCount = 0;
        int depth = 0;
        int maximumDepth = 0;

        for (int i = 0; i < instructions.size(); i++) {
            Instruction instruction = instructions.get(i);

            if (instruction == null || instruction.opcode == null) {
                throw new BytecodeException(
                    "Invalid instruction at position " + i
                );
            }

            Opcode opcode = instruction.opcode;

            if (opcode == Opcode.LOAD_CONST) {
                if (instruction.operand == null) {
                    throw new BytecodeException(
                        "LOAD_CONST requires an operand."
                    );
                }

                depth++;
            } else {
                if (instruction.operand != null) {
                    throw new BytecodeException(
                        opcode + " does not accept an operand."
                    );
                }

                switch (opcode) {
                    case BINARY_ADD:
                    case BINARY_MULTIPLY:
                        if (depth < 2) {
                            throw new BytecodeException(
                                "Stack underflow at instruction " + i
                            );
                        }
                        depth--;
                        break;

                    case PRINT:
                        if (depth < 1) {
                            throw new BytecodeException(
                                "Stack underflow at instruction " + i
                            );
                        }
                        depth--;
                        break;

                    case HALT:
                        haltCount++;
                        if (depth != 0) {
                            throw new BytecodeException(
                                "Stack must be empty at HALT."
                            );
                        }
                        break;

                    default:
                        break;
                }
            }

            maximumDepth = Math.max(maximumDepth, depth);
        }

        if (haltCount != 1) {
            throw new BytecodeException(
                "Exactly one HALT instruction is required."
            );
        }

        return maximumDepth;
    }

    void disassemble() {
        System.out.println("\nBYTECODE DISASSEMBLY");
        System.out.println("-".repeat(40));

        for (int i = 0; i < instructions.size(); i++) {
            Instruction instruction = instructions.get(i);

            String operand = instruction.operand == null
                ? ""
                : " " + instruction.operand;

            System.out.printf(
                "%04d  %s%s%n",
                i,
                instruction.opcode,
                operand
            );
        }
    }

    List<Long> execute() {
        validate();

        stack.clear();
        output.clear();
        instructionPointer = 0;
        halted = false;

        while (instructionPointer < instructions.size()) {
            Instruction instruction =
                instructions.get(instructionPointer++);

            switch (instruction.opcode) {
                case LOAD_CONST:
                    stack.add(instruction.operand);
                    break;

                case BINARY_ADD: {
                    long right = pop();
                    long left = pop();

                    stack.add(Math.addExact(left, right));
                    break;
                }

                case BINARY_MULTIPLY: {
                    long right = pop();
                    long left = pop();

                    stack.add(Math.multiplyExact(left, right));
                    break;
                }

                case PRINT: {
                    long value = pop();
                    output.add(value);

                    System.out.println("OUTPUT: " + value);
                    break;
                }

                case HALT:
                    halted = true;
                    return List.copyOf(output);

                default:
                    throw new BytecodeException("Unexpected opcode.");
            }
        }

        if (!halted) {
            throw new BytecodeException(
                "Execution terminated without HALT."
            );
        }

        return List.copyOf(output);
    }

    private long pop() {
        if (stack.isEmpty()) {
            throw new BytecodeException("Runtime stack underflow.");
        }

        return stack.remove(stack.size() - 1);
    }

    public static void main(String[] args) {
        try {
            List<Instruction> program = List.of(
                Instruction.load(7),
                Instruction.load(5),
                Instruction.of(Opcode.BINARY_ADD),
                Instruction.load(3),
                Instruction.of(Opcode.BINARY_MULTIPLY),
                Instruction.of(Opcode.PRINT),
                Instruction.of(Opcode.HALT)
            );

            PythonBytecodeVM vm = new PythonBytecodeVM(program);

            int maximumStack = vm.validate();

            System.out.println(
                "Python-Style Bytecode Virtual Machine"
            );
            System.out.println(
                "Instructions: " + program.size()
            );
            System.out.println(
                "Maximum stack depth: " + maximumStack
            );

            vm.disassemble();

            System.out.println("\nEXECUTION");

            List<Long> result = vm.execute();

            if (!result.equals(List.of(36L))) {
                throw new BytecodeException(
                    "Unexpected execution result."
                );
            }

            System.out.println(
                "\nAll validation checks passed."
            );

        } catch (ArithmeticException | BytecodeException error) {
            System.err.println(
                "Execution error: " + error.getMessage()
            );
            System.exit(1);
        }
    }
}
