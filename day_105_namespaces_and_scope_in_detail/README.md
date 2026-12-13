# Namespaces and Scope in Detail

## 1. Project Overview

This project demonstrates namespaces, lexical scope, variable declarations, variable shadowing, scope resolution, and qualified variable access.

It implements the same scope-management model independently in:

1. Python 3
2. JavaScript (Node.js)
3. C++17
4. Java 17
5. PostgreSQL

The implementations simulate the behavior of namespace-aware programming environments.

The central objective is to understand how programming languages organize identifiers, resolve variable references, and determine which declaration is accessible at a particular point in a program.

## 2. Problem Statement

Programming languages need mechanisms to organize identifiers and control their visibility.

Consider the following conceptual example:

    namespace global:
        language = Python
        version = 3

        scope A:
            language = JavaScript

            scope B:
                language = C++

Each scope introduces a different environment.

When the program accesses `language`:

- Inside scope B, the value is `C++`.
- Inside scope A, the value is `JavaScript`.
- Inside the global namespace, the value is `Python`.

This behavior is called variable shadowing.

The implementation must support:

- Creating independent namespaces.
- Creating nested lexical scopes.
- Declaring variables.
- Preventing duplicate declarations within the same scope.
- Allowing shadowing in child scopes.
- Searching parent scopes when a variable is not locally available.
- Updating the nearest existing declaration.
- Accessing root-level variables through namespace-qualified references.
- Displaying visible variables.
- Handling invalid identifiers and missing declarations.

## 3. Core Concepts

### 3.1 Namespace

A namespace is a logical container for identifiers.

It prevents naming conflicts between independent groups of declarations.

Example:

    namespace global:
        language = Python

    namespace database:
        language = SQL

Both namespaces can independently contain a variable named `language`.

The qualified references are:

    global::language
    database::language

Their values are independent.

### 3.2 Scope

Scope determines where an identifier can be accessed.

The implementation supports lexical scope.

Lexical scope is determined by the source-code structure rather than the sequence of function calls at runtime.

A child scope can access variables declared in its parent scopes unless a nearer declaration shadows them.

### 3.3 Global Scope

Global scope is the root scope of a namespace.

Variables declared there remain visible to nested scopes.

A namespace has exactly one root scope.

### 3.4 Local Scope

A local scope is a nested environment created inside another scope.

Local variables are visible within their own scope and nested child scopes.

After leaving a scope, its declarations are no longer visible through the active lexical environment.

### 3.5 Variable Shadowing

Shadowing happens when a nested scope declares a variable with the same name as a variable in an enclosing scope.

Example:

    outer:
        value = 10

        inner:
            value = 20

Inside the inner scope, `value` resolves to 20.

After returning to the outer scope, `value` resolves to 10.

Shadowing does not overwrite the parent's declaration.

### 3.6 Scope Resolution

Scope resolution determines which declaration an identifier refers to.

The lookup algorithm follows these steps:

1. Search the current scope.
2. If the identifier exists, return its value.
3. Otherwise, move to the parent scope.
4. Continue until a declaration is found.
5. If the root scope is reached without a match, report an undefined variable.

### 3.7 Namespace Qualification

A qualified identifier explicitly identifies its namespace.

For example:

    global::language

The implementation searches the namespace's root scope rather than the currently active lexical scope.

This makes namespace-level declarations independently accessible.

## 4. Architecture

The implementation uses three main data structures.

### Scope

Stores:

- Unique scope identifier.
- Parent scope reference.
- Local variable bindings.

### Namespace

Stores:

- Namespace name.
- Root scope.
- Currently active scope.

### Scope Manager

Stores:

- All namespaces.
- Active namespace.
- Scope identifier generator.
- Operations for declarations, assignments, and lookups.

Conceptual relationship:

    Scope Manager
        |
        +-- Namespace: global
        |       |
        |       +-- Root Scope
        |               |
        |               +-- Child Scope
        |                       |
        |                       +-- Nested Scope
        |
        +-- Namespace: database
                |
                +-- Root Scope

Each namespace maintains an independent scope hierarchy.

## 5. Implementation Details

### Python

The Python implementation uses:

- Classes and dataclasses.
- Dictionaries for variable storage.
- Object references for parent relationships.
- Type annotations.
- Custom exceptions.
- Regular expressions for identifier validation.

The `resolve()` method implements lexical lookup.

The `visible_variables()` method returns the nearest visible declaration of each variable.

### JavaScript

The JavaScript implementation uses:

- ES6 classes.
- `Map` for namespace and variable storage.
- Object references for scope relationships.
- Exceptions for invalid operations.
- Node.js readline for interactive execution.

The `Map` data structure provides efficient average-case lookup and insertion.

### C++17

The C++ implementation uses:

- Classes and encapsulation.
- `std::map` for ordered variable storage.
- `std::unique_ptr` for scope ownership.
- Raw non-owning parent pointers.
- `std::regex` for identifier validation.
- `std::runtime_error` for error handling.

The namespace owns all scope objects through smart pointers.

Parent pointers do not own their referenced objects.

### Java 17

The Java implementation uses:

- Object-oriented programming.
- Static nested classes.
- `TreeMap` for ordered variable storage.
- References for parent relationships.
- `Pattern` for identifier validation.
- Custom runtime exceptions.
- Try-with-resources for input handling.

The garbage collector manages object memory.

### PostgreSQL

The SQL implementation uses:

- A dedicated database schema.
- Relational tables.
- Primary and foreign keys.
- Unique constraints.
- Check constraints.
- PL/pgSQL functions.
- Recursive common table expressions.
- Window functions.
- Row-level locking during assignment.

The relational model consists of three main tables.

**namespaces**

Stores namespace definitions.

**scopes**

Stores scope identifiers and parent-child relationships.

**bindings**

Stores variable names and their values.

A recursive CTE traverses the scope hierarchy during variable resolution.

A window function identifies the nearest visible declaration.

## 6. Interactive Command Reference

The Python, JavaScript, C++, and Java implementations support the same command interface.

| Command | Purpose |
|---|---|
| `namespace NAME` | Create or select a namespace |
| `enter` | Create a nested scope |
| `exit` | Return to the parent scope |
| `let NAME VALUE` | Declare a variable |
| `set NAME VALUE` | Update the nearest declaration |
| `get NAME` | Resolve a variable |
| `get NAMESPACE::NAME` | Resolve a root namespace variable |
| `show` | Display visible variables |
| `help` | Display available commands |
| `quit` | Terminate execution |

Identifiers must begin with a letter or underscore.

They may contain letters, numbers, and underscores.

Values are single tokens without whitespace.

## 7. Execution Instructions

### 7.1 Python

Save the Python implementation as:

    namespaces_scope.py

Execute:

    python namespaces_scope.py

Run automated demonstration assertions:

    python namespaces_scope.py --demo

Requirements:

- Python 3.9 or newer.
- No third-party dependencies.

### 7.2 JavaScript

Save the JavaScript implementation as:

    namespaces_scope.js

Execute:

    node namespaces_scope.js

Run demonstration assertions:

    node namespaces_scope.js --demo

Requirements:

- Node.js 18 or newer.
- No external packages.

### 7.3 C++17

Save the implementation as:

    namespaces_scope.cpp

Compile using:

    g++ -std=c++17 -O2 -Wall -Wextra -pedantic namespaces_scope.cpp -o namespaces_scope

Run:

    ./namespaces_scope

Run demonstration assertions:

    ./namespaces_scope --demo

On Windows PowerShell:

    g++ -std=c++17 -O2 -Wall -Wextra -pedantic namespaces_scope.cpp -o namespaces_scope.exe

    .\namespaces_scope.exe

Run demonstration assertions:

    .\namespaces_scope.exe --demo

Requirements:

- GCC or another C++17-compatible compiler.

### 7.4 Java 17

Save the implementation as:

    NamespacesScope.java

Compile:

    javac NamespacesScope.java

Execute:

    java NamespacesScope

Run demonstration assertions:

    java NamespacesScope --demo

Requirements:

- Java Development Kit 17 or newer.

### 7.5 PostgreSQL

Save the SQL implementation as:

    namespaces_scope.sql

Execute:

    psql -U postgres -d your_database -f namespaces_scope.sql

Alternatively, execute the complete script in pgAdmin Query Tool.

Requirements:

- PostgreSQL 12 or newer.
- Permission to create the `scope_demo` schema, tables, functions, and triggers.

The script creates its schema and database objects and runs demonstration assertions.

Run the script in a dedicated development database because it retains demonstration records when executed repeatedly.

## 8. Demonstration

The following example demonstrates the core behavior.

Start any of the interactive implementations.

Enter:

    namespace global
    let language Python
    let version 3
    enter
    let language JavaScript
    get language
    get version
    enter
    let language C++
    get language
    show
    exit
    get language
    exit
    get language

Expected important lookup results:

| Operation | Result |
|---|---|
| Root lookup | Python |
| First nested lookup | JavaScript |
| Second nested lookup | C++ |
| After leaving second scope | JavaScript |
| After leaving first scope | Python |

Now demonstrate namespace isolation:

    namespace database
    let language SQL
    get language
    get global::language

Expected results:

    SQL
    Python

The two namespaces maintain independent variable declarations.

## 9. Validation and Error Handling

The implementations enforce the following rules:

| Condition | Expected behavior |
|---|---|
| Invalid identifier | Reject declaration or lookup |
| Duplicate declaration in same scope | Reject declaration |
| Same name in nested scope | Allow shadowing |
| Undefined variable | Report an error |
| Assignment to undefined variable | Reject assignment |
| Unknown namespace | Report an error |
| Invalid qualified reference | Reject reference |
| Exit from root scope | Reject operation |
| Empty command | Ignore |
| Unknown command | Report an error |

The PostgreSQL implementation uses database constraints to protect relational integrity.

Its variable update operation locks the selected binding before modification.

## 10. Complexity Analysis

Let:

- N = number of namespaces.
- D = lexical nesting depth.
- V = number of variables in the relevant scope.
- S = number of scope records.
- B = number of variable bindings.

### Namespace Operations

Namespace lookup and selection:

- Python dictionary: average O(1).
- JavaScript Map: average O(1).
- C++ std::map: O(log N).
- Java TreeMap: O(log N).
- PostgreSQL indexed lookup: approximately O(log N).

### Scope Creation

Creating a child scope takes:

- O(1) for the in-memory implementations.
- O(log S) for PostgreSQL's indexed relational operations.

### Variable Declaration

For hash-based implementations:

- Average O(1).

For ordered-map implementations:

- O(log V).

For PostgreSQL:

- Approximately O(log B), with additional foreign-key and uniqueness checks.

### Variable Lookup

The algorithm checks the current scope and then its ancestors.

If each scope uses a hash-based map:

- Average O(D).

For ordered-map implementations:

- O(D log V), assuming comparable scope sizes.

For PostgreSQL:

- Recursive hierarchy traversal plus indexed binding lookups.
- The cost depends on nesting depth, binding count, and database indexes.

### Variable Assignment

Assignment first resolves the nearest declaration.

Its complexity is therefore similar to lookup, followed by an average O(1) hash-map update or O(log V) ordered-map update.

### Visible Variable Inspection

If Vtotal represents all bindings in the accessible scope chain:

- Traversal: O(D + Vtotal) for hash-based storage.
- Sorting: O(K log K), where K is the number of distinct visible variables.

The ordered-map implementations maintain sorted results during insertion.

## 11. Important Technical Considerations

### Lexical Scope Versus Dynamic Scope

Lexical scope resolves identifiers according to program structure.

Dynamic scope resolves identifiers using the runtime call chain.

This project implements lexical scope.

### Namespace Versus Scope

These concepts are related but different.

A namespace organizes identifiers into separate naming containers.

A scope determines the visibility and accessibility of declarations.

A namespace can contain multiple nested scopes.

### Declaration Versus Assignment

Declaration creates a new binding in the current scope.

Assignment modifies the nearest existing binding.

This distinction is essential for correctly implementing shadowing.

### Shadowing Versus Overwriting

Shadowing creates another declaration in a nested scope.

Overwriting changes an existing declaration's value.

The project implements these operations separately.

### Lexical Scope Versus Closures

Closures retain access to variables from their enclosing lexical environment.

The project models lexical parent relationships but does not implement executable functions or closure capture.

### Scope Lifetime

In this implementation, leaving a scope changes the active scope pointer.

The stored scope objects remain available internally.

This supports the demonstration model but is not a complete simulation of automatic stack-frame destruction or memory reclamation in a programming language runtime.

### PostgreSQL Concurrency

The PostgreSQL assignment function uses row-level locking to protect the selected binding during updates.

The demonstration is designed for a single logical scope-management session.

A production multi-user scope engine would also need explicit session ownership, authorization, scope-stack state, transaction isolation decisions, and concurrency controls.

## 12. Security Considerations

The implementations include:

- Strict identifier validation.
- Separation of namespace and variable names.
- Rejection of malformed qualified references.
- Explicit handling of undefined variables.
- Duplicate declaration protection.
- Database referential integrity.
- Parameterized relational operations within PL/pgSQL.
- No dynamic SQL execution based on user-provided identifiers.

The command-line implementations treat values as plain strings rather than executable expressions.

The PostgreSQL implementation should be deployed with restricted database permissions rather than granting application users unrestricted access to the schema.

## 13. Testing Strategy

The built-in demonstration assertions cover:

1. Namespace creation.
2. Global variable declaration.
3. Nested scope creation.
4. Variable shadowing.
5. Parent variable visibility.
6. Nested scope restoration.
7. Root scope restoration.
8. Assignment to an outer declaration.
9. Namespace isolation.
10. Qualified namespace lookup.

The `--demo` mode is available in the Python, JavaScript, C++, and Java implementations.

The PostgreSQL script executes equivalent assertions inside a PL/pgSQL block.

## 14. Learning Outcomes

After completing this project, the learner should understand:

- How namespaces prevent naming conflicts.
- How lexical scope works.
- How global and local variables differ.
- How nested environments are represented.
- How variable shadowing works.
- How identifiers are resolved.
- How declarations differ from assignments.
- How parent-child scope relationships are implemented.
- How recursive SQL queries can model hierarchical structures.
- How different programming languages implement equivalent concepts using native data structures.

## 15. Final Project Structure

    namespaces-scope/
    |
    +-- namespaces_scope.py
    |
    +-- namespaces_scope.js
    |
    +-- namespaces_scope.cpp
    |
    +-- NamespacesScope.java
    |
    +-- namespaces_scope.sql
    |
    +-- README.md

## 16. Conclusion

This project provides five independent implementations of namespace management and lexical scope resolution.

It connects programming-language theory with practical software engineering concepts, including hierarchical data structures, symbol tables, identifier resolution, variable shadowing, relational modeling, validation, and error handling.

The implementations provide a foundation for understanding how compilers, interpreters, programming languages, and database systems organize names and resolve identifiers.
