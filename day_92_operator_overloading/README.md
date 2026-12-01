# Operator Overloading

## 1. Introduction

Operator overloading is a programming-language feature that allows operators such as `+`, `-`, `*`, `/`, `==`, and `<` to perform operations on user-defined data types.

Normally, operators work with built-in types such as integers, floating-point numbers, and strings. Operator overloading extends their behavior to objects representing domain-specific concepts.

For example, two monetary values can be added using `+`, and two mathematical vectors can be combined using `+`.

The central principle is that an overloaded operator should preserve a meaningful relationship between the operator's established meaning and the behavior of the custom type.

## 2. Core Concepts

### Operator

An operator is a symbol or keyword that performs an operation on one or more operands.

Examples:

| Operator | Conventional meaning |
|---|---|
| `+` | Addition |
| `-` | Subtraction |
| `*` | Multiplication |
| `/` | Division |
| `==` | Equality |
| `<` | Less than |
| `>` | Greater than |
| `<<` | Stream insertion in C++ |

### Operand

An operand is a value or object on which an operator acts.

For the expression `a + b`:

- `a` is the left operand.
- `+` is the operator.
- `b` is the right operand.

### Operator overloading

Operator overloading defines how an operator behaves when its operands belong to a custom data type.

For example:

`Money("100") + Money("50")`

The operation produces a new monetary object rather than performing ordinary integer addition.

### Unary and binary operators

Unary operators operate on one operand.

Examples:

- `-value`
- `+value`
- `!value`

Binary operators operate on two operands.

Examples:

- `a + b`
- `a - b`
- `a * b`
- `a == b`

### Operator precedence and associativity

Operator precedence determines which operations are evaluated first.

Associativity determines how operators with the same precedence are grouped.

Operator overloading generally preserves the language's existing precedence and associativity rules. It does not create new precedence rules for custom types.

## 3. Python Implementation

Python supports operator overloading through special methods, commonly called dunder methods because their names begin and end with double underscores.

| Special method | Operator or behavior |
|---|---|
| `__add__` | `+` |
| `__sub__` | `-` |
| `__mul__` | `*` |
| `__truediv__` | `/` |
| `__eq__` | `==` |
| `__lt__` | `<` |
| `__neg__` | Unary `-` |
| `__abs__` | `abs()` |
| `__str__` | String conversion |
| `__repr__` | Object representation |
| `__iter__` | Iteration |
| `__getitem__` | Indexed access |
| `__len__` | Length |

### Monetary operations

The `Money` class represents monetary amounts using Python's `Decimal` type.

It implements:

- Addition between compatible currencies.
- Subtraction between compatible currencies.
- Multiplication by a scalar.
- Division by a nonzero scalar.
- Equality and ordering comparisons.
- Unary negation and absolute value.

Currency compatibility is checked before arithmetic and comparison operations.

For example, adding INR to USD raises a `CurrencyMismatchError`.

Using `Decimal` avoids many binary floating-point representation problems associated with financial calculations.

The class is immutable through `dataclass(frozen=True)`. Arithmetic produces new objects rather than modifying existing monetary values.

### Vector operations

The `Vector` class represents a mathematical vector as an immutable tuple.

Its overloaded operators support:

| Expression | Operation |
|---|---|
| `a + b` | Vector addition |
| `a - b` | Vector subtraction |
| `a * scalar` | Scalar multiplication |
| `a * b` | Dot product |
| `a / scalar` | Scalar division |
| `-a` | Vector negation |
| `abs(a)` | Vector magnitude |

Vector addition and subtraction require equal dimensions.

The multiplication operator has two meanings depending on the right operand. Multiplication by a scalar produces another vector, while multiplication by another vector produces a scalar dot product.

This demonstrates operand-dependent behavior.

### Reverse operators

Python provides reverse special methods such as `__rmul__`.

These methods allow expressions such as:

`3 * vector`

even when the scalar is the left operand.

### Validation and exceptions

The implementation checks:

- Currency format.
- Currency compatibility.
- Numeric finiteness.
- Vector dimensions.
- Division by zero.
- Invalid operand types.

The assertion suite tests normal calculations and expected failure conditions.

## 4. JavaScript Implementation

JavaScript does not provide general-purpose user-defined operator overloading in standard ECMAScript.

A developer cannot define a custom implementation of `+` for an ordinary class in the same way as in Python or C++.

The JavaScript implementation therefore uses explicit methods.

### Explicit arithmetic methods

The `Money` class implements:

- `add()`
- `subtract()`
- `multiply()`
- `divide()`
- `compare()`
- `equals()`

The `Vector` class implements:

- `add()`
- `subtract()`
- `scale()`
- `dot()`
- `magnitude()`
- `equals()`

These methods communicate the operation directly and avoid relying on implicit type conversion.

### Encapsulation

Private class fields use the `#` syntax.

This prevents external code from directly modifying the internal monetary amount or vector elements.

The objects are immutable after construction.

### Event-driven calculation engine

The `CalculationEngine` class extends Node.js `EventEmitter`.

It provides:

- A registry of named operations.
- Validation of operation registration.
- Asynchronous operation execution.
- Calculation history.
- Completion events.
- Failure events.

The `Map` data structure stores the available operations.

Promises allow operations to participate in asynchronous application workflows even when their current implementations perform local calculations.

### Important distinction

JavaScript's built-in operators still work with custom objects, but their behavior follows the language's coercion and primitive-conversion rules.

Methods such as `Symbol.toPrimitive` can influence certain conversions. They do not provide unrestricted custom operator definitions.

Explicit methods are therefore the more predictable domain-modeling approach in this implementation.

## 5. C++17 Implementation

C++ provides extensive support for user-defined operator overloading.

An overloaded operator is implemented as a member function or a non-member function, depending on the operation and design requirements.

### Member operator functions

The `Money` class defines:

- `operator+`
- `operator-`
- `operator*`
- `operator/`
- `operator==`
- `operator<`

These operators provide natural arithmetic and comparison syntax.

### Friend functions

The stream insertion operator is implemented as a friend function:

`operator<<`

This allows the custom object to participate in standard output operations.

For example:

`cout << money;`

The operator receives an output stream and a constant reference to the monetary object.

### Vector implementation

The C++ `Vector` class supports:

- Vector addition.
- Vector subtraction.
- Scalar multiplication.
- Dot product.
- Scalar division.
- Magnitude calculation.
- Stream insertion.

The STL provides `transform()` for element-wise operations and `inner_product()` for the dot product and magnitude calculation.

These algorithms avoid unnecessary manual indexing and make the implementation more expressive.

### Return-by-value and immutability

Arithmetic operators return new objects.

The original operands remain unchanged.

This approach reduces unexpected state changes and makes arithmetic expressions easier to reason about.

### Overflow and validation

The monetary implementation stores amounts in integer minor units rather than floating-point values.

For example, INR 100.50 is represented as 10050 minor units.

This avoids binary floating-point representation errors for the supported two-decimal monetary model.

The implementation also checks arithmetic overflow, invalid currencies, incompatible operands, and division by zero.

The integer-based model has a limitation: currencies with different minor-unit conventions require currency-specific precision handling.

## 6. Java 17 Implementation

Java 17 does not support user-defined operator overloading.

The arithmetic operators are defined by the Java language and cannot be reassigned to custom classes.

Java applications generally use named methods to represent domain-specific operations.

### BigDecimal for financial calculations

The `Money` class uses `BigDecimal` instead of `double`.

This supports controlled decimal arithmetic and explicit rounding.

The implementation uses `RoundingMode.HALF_EVEN` when normalizing monetary amounts.

The class implements `Comparable<Money>` to support ordering through `compareTo()`.

### Records

The `Vector` class is implemented as a Java record.

Records provide concise data-oriented classes with final component fields and generated accessors.

The compact constructor validates the vector and creates an immutable copy of the supplied list.

### Enterprise domain modeling

The repository-governance model demonstrates a second application of domain-specific methods.

It defines:

- `PullRequest`
- `Reviewer`
- `ReviewDecision`
- `ProtectionPolicy`
- `ReviewState`
- `CheckState`
- `PullRequestState`

The `PullRequest` class manages its lifecycle and review information.

The `ProtectionPolicy` record defines repository-level merge requirements.

The `evaluate()` method returns policy violations, while `merge()` changes the request state only when all conditions are satisfied.

This is an example of explicit behavioral modeling rather than operator overloading.

### Approval eligibility

The implementation distinguishes approval decisions from review assignment.

Only active, authorized, assigned reviewers can submit reviews.

Only current approvals count toward the approval threshold.

A stale approval does not contribute to the eligible approval count.

This makes the policy calculation explicit and auditable.

## 7. PostgreSQL Implementation

PostgreSQL supports user-defined operators through SQL functions and operator definitions.

This enables database-level operator overloading for custom data types.

The SQL implementation defines a composite type named `point2d`.

It represents a two-dimensional vector using two numeric components:

- `x`
- `y`

### Custom functions

The implementation defines functions for:

| Function | Purpose |
|---|---|
| `point_add` | Adds two vectors |
| `point_subtract` | Subtracts two vectors |
| `point_scale` | Multiplies a vector by a scalar |
| `point_dot` | Calculates the dot product |
| `point_equal` | Compares two vectors |
| `point_not_equal` | Checks vector inequality |
| `point_magnitude` | Calculates vector magnitude |
| `validate_point` | Checks vector validity |

### CREATE OPERATOR

PostgreSQL's `CREATE OPERATOR` statement associates an operator symbol with a function.

For example, the addition operator connects:

- Left operand: `point2d`
- Right operand: `point2d`
- Implementation function: `point_add`

The expression uses PostgreSQL's operator syntax:

`OPERATOR(operator_lab.+)`

Schema qualification is useful because custom operators can share symbols with built-in operators.

### Operator overloading in databases

Database operator definitions differ from application-language operator definitions.

A PostgreSQL operator is a database object that references a compatible function.

Its behavior is available to SQL expressions and database queries.

The function's argument and return types determine the applicable operation.

### Integrity constraints

The `vector_experiments` table stores input vectors.

The `calculation_results` table stores operation outputs.

The database uses:

- Primary keys.
- Foreign keys.
- Unique constraints.
- Check constraints.
- Indexes.
- Triggers.

The result-shape constraint ensures that vector operations produce vector results and dot-product operations produce scalar results.

### Stored procedure

The `process_experiment()` procedure retrieves an experiment, validates the scaling factor, and records four operations.

It uses row-level locking through `FOR UPDATE` to protect the selected experiment during processing.

### Reporting

The `experiment_report` view calculates:

- Vector addition.
- Vector subtraction.
- Dot product.
- Vector magnitudes.
- Number of recorded operations.

The reporting queries demonstrate retrieval, aggregation, validation, and workflow status determination.

## 8. Comparison Across Languages

| Feature | Python | JavaScript | C++17 | Java 17 | PostgreSQL |
|---|---|---|---|---|---|
| User-defined operator overloading | Yes | No general support | Yes | No | Yes |
| Custom arithmetic | Dunder methods | Explicit methods | Operator functions | Explicit methods | SQL functions and operators |
| Custom equality | `__eq__` | Explicit method | `operator==` | `equals()` | Custom equality operator |
| Custom comparison | Comparison methods | Explicit method | Comparison operators | `Comparable` | Custom operators |
| Immutable domain model | Dataclasses | Private fields and frozen objects | Const-oriented design | Records and final fields | Constraints and immutable functions |
| Generic arithmetic | Method dispatch | Named methods | Operator resolution | Named methods | Function signatures |
| Error handling | Exceptions | Exceptions and rejected promises | Exceptions | Exceptions | SQL exceptions |

## 9. Operator Overloading Design Principles

### Semantic consistency

An overloaded operator should behave in a manner consistent with its conventional meaning.

Examples:

- `+` should represent a meaningful combination.
- `-` should represent subtraction or difference.
- `*` should represent multiplication or another clearly defined mathematical operation.
- `==` should represent equality.

Using an arithmetic operator for unrelated operations can make code difficult to understand.

### Type safety

Operators should reject incompatible operands.

Examples:

- INR cannot be directly added to USD without a conversion mechanism.
- Vectors of different dimensions cannot be added.
- Division by zero must be rejected.

### Immutability

Returning new objects instead of modifying existing operands makes expressions easier to understand.

For example:

`result = first + second`

should not unexpectedly change `first` or `second`.

### Precision

Financial calculations require deliberate numeric representation.

Suitable approaches include:

- Python `Decimal`.
- C++ integer minor units.
- Java `BigDecimal`.
- PostgreSQL `NUMERIC`.

JavaScript `Number` uses binary floating-point arithmetic. It is unsuitable for unrestricted financial precision. Integer minor units or a decimal arithmetic implementation are preferable for production financial systems.

### Performance

Performance depends on the data type and operation.

| Operation | Typical complexity |
|---|---|
| Money addition | O(1) |
| Money comparison | O(1) |
| Vector addition | O(n) |
| Vector subtraction | O(n) |
| Vector scaling | O(n) |
| Vector dot product | O(n) |
| Vector magnitude | O(n) |

For large numerical workloads, memory allocation and repeated copying can become significant.

C++ move semantics and carefully designed value types can reduce unnecessary copies.

Python and Java implementations can use optimized numerical representations when processing large arrays.

## 10. Common Errors and Limitations

| Problem | Cause | Appropriate control |
|---|---|---|
| Incorrect arithmetic | Wrong operator implementation | Unit tests and mathematical invariants |
| Incompatible operands | Different currencies or dimensions | Type and compatibility validation |
| Division by zero | Invalid divisor | Explicit exception |
| Floating-point inaccuracies | Binary representation | Decimal or integer arithmetic |
| Unexpected mutation | Operators modify original objects | Immutable objects |
| Ambiguous semantics | Operator has unrelated meanings | Explicit domain methods |
| Excessive allocations | Every operation creates new objects | Efficient memory management |
| Unexpected implicit conversion | Language coercion rules | Strict validation |
| Database operator ambiguity | Multiple matching signatures | Explicit types and schema qualification |

## 11. Practical Applications

Operator overloading is particularly useful when a custom type has a well-established mathematical or logical interpretation.

Common application areas include:

- Mathematical vectors and matrices.
- Complex numbers.
- Financial amounts.
- Physical quantities and measurement units.
- Scientific computing.
- Geometric transformations.
- Date and time arithmetic.
- Symbolic mathematics.
- Database-specific data types.

It is less suitable when an operation has ambiguous business meaning or requires complicated policy decisions.

In those situations, named methods provide clearer intent.

## 12. Technical Execution

### Python

Run the script using Python 3:

`python operator_overloading.py`

The program demonstrates monetary calculations, vector arithmetic, exception handling, and assertions.

### JavaScript

Run with Node.js:

`node operator_overloading.js`

The program demonstrates explicit domain operations, asynchronous execution, event handling, and operation history.

### C++17

Compile using:

`g++ -std=c++17 -O2 -Wall -Wextra -pedantic operator_overloading.cpp -o operator_overloading`

Execute:

`./operator_overloading`

### Java 17

Compile:

`javac --release 17 OperatorOverloading.java`

Execute:

`java OperatorOverloading`

### PostgreSQL

Execute the SQL script using a PostgreSQL client connected to a database in which the executing role has permission to create schemas, types, functions, operators, tables, and procedures.

The script creates the `operator_lab` schema and its associated objects.

## 13. Educational Outcomes

The five implementations demonstrate different approaches to custom operation semantics.

- Python demonstrates special methods and reverse operator dispatch.
- JavaScript demonstrates explicit domain methods and event-driven execution in a language without general user-defined operator overloading.
- C++17 demonstrates native operator-function definitions and stream integration.
- Java 17 demonstrates strongly typed domain methods and enterprise policy modeling.
- PostgreSQL demonstrates database-level custom operators backed by SQL functions.

The important distinction is between language-supported operator overloading and explicit methods that provide equivalent domain functionality.

Operator overloading is most effective when it improves readability, preserves semantic consistency, enforces type compatibility, and makes domain-specific operations easier to express.
