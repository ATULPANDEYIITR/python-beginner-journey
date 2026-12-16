# Python Bytecode: Educational Virtual Machine

## 1. Project overview

This project demonstrates Python-style bytecode execution through six independent implementations:

1. Python 3
2. JavaScript (Node.js)
3. C++17
4. Java 17
5. PostgreSQL
6. README documentation

The project implements a small stack-based virtual machine (VM) that demonstrates how bytecode instructions are validated, decoded, disassembled, and executed.

The example program evaluates:

    (7 + 5) * 3

Expected output:

    36

Important distinction: This project implements an educational Python-style bytecode instruction set. It does not reproduce CPython's actual internal bytecode format or execute native .pyc files.

## 2. Problem definition

Bytecode is an intermediate representation of a program that can be executed by a virtual machine.

Python normally compiles source code into code objects containing bytecode instructions. CPython executes these instructions using its interpreter.

This project demonstrates the fundamental concepts behind that process:

- Instruction representation
- Opcodes and operands
- Operand stack management
- Instruction decoding
- Bytecode disassembly
- Static stack validation
- Runtime execution
- Arithmetic operations
- Output generation
- Program termination

The educational instruction set contains five operations.

| Opcode | Operand | Description |
|---|---|---|
| LOAD_CONST | Integer | Pushes a constant onto the stack |
| BINARY_ADD | None | Adds the top two stack values |
| BINARY_MULTIPLY | None | Multiplies the top two stack values |
| PRINT | None | Removes and displays the top stack value |
| HALT | None | Terminates execution |

## 3. Bytecode program

The example program is represented by these instructions:

    0000 LOAD_CONST 7
    0001 LOAD_CONST 5
    0002 BINARY_ADD
    0003 LOAD_CONST 3
    0004 BINARY_MULTIPLY
    0005 PRINT
    0006 HALT

The program performs the following operations:

1. Push 7 onto the stack.
2. Push 5 onto the stack.
3. Add the two values.
4. Push 3 onto the stack.
5. Multiply the previous result by 3.
6. Display the result.
7. Stop execution.

## 4. Virtual machine architecture

The implementation uses a stack-based execution model.

### Instruction decoder

The decoder identifies the operation represented by each instruction and determines whether it requires an operand.

### Operand stack

The operand stack temporarily stores values used by arithmetic instructions.

For example:

    LOAD_CONST 7
    LOAD_CONST 5

Produces:

    [7, 5]

After BINARY_ADD:

    [12]

After LOAD_CONST 3:

    [12, 3]

After BINARY_MULTIPLY:

    [36]

### Instruction pointer

The instruction pointer identifies the next instruction to execute.

It advances after each instruction and stops when HALT is encountered.

### Bytecode validator

Before execution, the validator checks:

- Whether the instruction sequence is non-empty.
- Whether all opcodes are supported.
- Whether operands are valid.
- Whether exactly one HALT instruction exists.
- Whether HALT is the final instruction.
- Whether arithmetic operations have sufficient stack values.
- Whether PRINT has a value available.
- Whether the stack is empty at termination.

Static stack-depth validation prevents predictable stack underflow errors before execution.

## 5. Implementation details

### Python

Uses Python classes and dataclasses to represent instructions.

The implementation provides:

- Instruction validation
- Stack-based execution
- Bytecode disassembly
- Runtime exception handling
- Maximum stack-depth calculation

Python lists provide dynamic stack storage.

### JavaScript

Uses ES6 classes, arrays, and JavaScript exception handling.

The implementation uses safe-integer validation to prevent unsupported integer constants and maintains an explicit instruction pointer.

### C++17

Uses:

- Enumerations for opcode representation
- Structures for instructions
- STL vectors for stack storage
- Exceptions for runtime errors
- Checked integer arithmetic

The implementation detects signed 64-bit integer overflow.

### Java 17

Uses:

- Enumerations
- Immutable instruction objects
- Java collections
- Runtime exceptions
- Math.addExact()
- Math.multiplyExact()

The implementation detects arithmetic overflow and returns immutable output results.

### PostgreSQL

Uses relational tables to store bytecode instructions and execution results.

The SQL implementation uses:

- CHECK constraints
- Primary keys
- Foreign keys
- PL/pgSQL control structures
- BIGINT arithmetic
- NUMERIC intermediate calculations
- Transactional execution

The instruction table stores the program, while the execution-results table stores generated output.

## 6. Execution instructions

### Python 3

Save the first implementation as:

    python_bytecode.py

Run:

    python python_bytecode.py

### JavaScript

Save the second implementation as:

    python_bytecode.js

Run:

    node python_bytecode.js

No external npm packages are required.

### C++17

Save the third implementation as:

    python_bytecode.cpp

Compile:

    g++ -std=c++17 -O2 -Wall -Wextra -pedantic python_bytecode.cpp -o python_bytecode

Run:

    ./python_bytecode

On Windows PowerShell:

    g++ -std=c++17 -O2 -Wall -Wextra python_bytecode.cpp -o python_bytecode.exe
    .\python_bytecode.exe

### Java 17

Save the fourth implementation as:

    PythonBytecodeVM.java

Compile:

    javac PythonBytecodeVM.java

Run:

    java PythonBytecodeVM

### PostgreSQL

Save the fifth implementation as:

    python_bytecode.sql

Execute using PostgreSQL:

    psql -U postgres -d postgres -f python_bytecode.sql

Alternatively, execute the complete script through pgAdmin's Query Tool.

The script creates two tables:

- bytecode_instructions
- bytecode_execution_results

It recreates these demonstration tables when executed again.

## 7. Expected output

All five implementations execute the same logical program.

Expected result:

    OUTPUT: 36

The validation process also reports:

    Instructions: 7
    Maximum stack depth: 2
    All validation checks passed.

The precise formatting varies between implementations.

## 8. Validation and security

The implementations include multiple defensive checks.

### Input validation

- Reject empty instruction sequences.
- Reject unsupported opcodes.
- Reject missing operands.
- Reject unexpected operands.
- Require a valid termination instruction.

### Stack safety

- Check stack depth before arithmetic.
- Check stack depth before output.
- Require an empty stack at termination.
- Reset execution state before a new execution.

### Arithmetic safety

C++ and Java detect integer overflow.

PostgreSQL uses NUMERIC intermediate calculations to detect BIGINT overflow.

JavaScript validates constants using Number.isSafeInteger.

Python uses arbitrary-precision integers.

### Execution safety

The VM executes only its explicitly supported instruction set.

It does not evaluate arbitrary source strings, execute shell commands, access files, or dynamically load executable code.

The PostgreSQL script uses fixed instructions and does not execute dynamically constructed SQL.

For production bytecode interpreters, additional protections should include instruction-count limits, memory limits, execution timeouts, and strict operand validation.

## 9. Complexity analysis

Let:

- N = number of bytecode instructions.
- S = maximum operand stack depth.

| Operation | Time complexity |
|---|---|
| Instruction validation | O(N) |
| Stack-depth analysis | O(N) |
| Disassembly | O(N) |
| Bytecode execution | O(N) |
| Overall execution and validation | O(N) |

Space complexity:

    O(N + S)

The instruction sequence requires O(N) storage, while the execution stack requires O(S) storage.

For this example:

    N = 7
    S = 2

Each instruction is validated and executed a constant number of times.

## 10. Python bytecode and CPython considerations

Actual CPython bytecode differs from the educational instruction set in this project.

For real Python bytecode inspection, Python provides the built-in dis module.

Example:

    import dis

    def calculate():
        return (7 + 5) * 3

    dis.dis(calculate)

Other useful inspection tools include:

- compile(): Compiles Python source into a code object.
- dis.dis(): Disassembles Python code.
- dis.get_instructions(): Retrieves instruction objects.
- dis.Bytecode(): Provides a bytecode representation.
- code.co_code: Exposes the bytecode bytes.
- code.co_consts: Exposes constants referenced by a code object.
- code.co_names: Exposes referenced names.

CPython bytecode is version-dependent. Opcode definitions, instruction formats, cache entries, and execution behavior can change between Python releases.

For this reason, actual CPython bytecode should be inspected using tools compatible with the Python version that produced it.

A .pyc file also contains a header and serialized code-object information. It should not be treated as a simple sequence of universally portable instructions.

## 11. Technical limitations

This implementation is intended for learning and experimentation.

It does not implement:

- Actual CPython opcode compatibility
- Python code-object serialization
- .pyc file parsing
- Function calls
- Variables and namespaces
- Conditional jumps
- Loops
- Exception tables
- Generator execution
- Coroutine execution
- Object-oriented bytecode operations
- Python's complete numeric and dynamic type system

The custom instruction set can be extended to introduce these concepts progressively.

## 12. Future development

Potential improvements include:

1. Add LOAD_NAME and STORE_NAME instructions.
2. Introduce local-variable storage.
3. Add comparison operations.
4. Implement conditional jumps.
5. Introduce loop execution.
6. Add function calls and return instructions.
7. Implement a bytecode assembler.
8. Introduce instruction tracing and profiling.
9. Add configurable execution limits.
10. Develop a CPython .pyc inspection utility.

## 13. Learning outcomes

After completing this project, learners should understand:

- How bytecode represents program operations.
- How an interpreter processes instructions.
- How stack-based virtual machines operate.
- How instruction pointers control execution.
- How bytecode validation prevents invalid operations.
- How disassembly exposes an intermediate representation.
- How Python bytecode relates to CPython internals.
- How the same virtual-machine design can be implemented in multiple programming languages.

The project provides a foundation for studying interpreters, compilers, virtual machines, programming-language implementation, and Python runtime internals.
