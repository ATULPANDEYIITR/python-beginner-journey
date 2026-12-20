# Day 108: Method Resolution Order and Descriptors

## 1. Learning objective

This day studies two advanced parts of Python's object model:

1. Method Resolution Order (MRO), which determines where Python looks for an attribute or method in an inheritance hierarchy.
2. Descriptors, which allow an object to control how another object's attributes are read, assigned, and deleted.

The examples use a data pipeline with multiple mixins and a Wallet class with a validated balance.

## 2. Method Resolution Order

When a class inherits from more than one base class, Python needs a predictable rule for deciding which implementation is selected. Python uses the C3 linearization algorithm to calculate the class's MRO.

For this hierarchy:

    WorkflowBase
       /      \
    Audit   Validation
       \      /
      DataPipeline

The resulting order is:

    DataPipeline -> AuditMixin -> ValidationMixin -> WorkflowBase -> object

The actual order is available through DataPipeline.__mro__ or DataPipeline.mro().

### Cooperative multiple inheritance

The super() function does not simply mean "call my parent". It means "continue lookup at the next class in the current MRO".

That distinction is essential in multiple inheritance. Each mixin performs its own work and calls super(), allowing the chain to continue exactly once. A cooperative design requires compatible method signatures and a common endpoint.

### Why C3 matters

C3 provides a consistent ordering that respects local base-class order and monotonicity. It avoids arbitrary or contradictory method selection in diamond-shaped hierarchies.

## 3. Descriptor protocol

A descriptor is an object that defines one or more of these special methods:

- __get__(self, instance, owner)
- __set__(self, instance, value)
- __delete__(self, instance)

A descriptor implementing __get__ and __set__ is a data descriptor. A descriptor that only implements __get__ is a non-data descriptor.

The PositiveNumber example is a data descriptor. It:

1. Receives its attribute name through __set_name__.
2. Returns itself when accessed through the class.
3. Reads the instance-specific stored value through __get__.
4. validates assigned values through __set__.
5. Rejects booleans, non-numeric values, and values that are not positive.

Descriptors are useful for reusable validation, computed attributes, lazy loading, managed access, and framework fields.

## 4. Python implementation

Run:

    python day_108_method_resolution_order_and_descriptors.py

The program prints the calculated MRO, demonstrates cooperative execution, reads and updates two Wallet objects, and checks that invalid values are rejected.

Expected concepts:

    DataPipeline -> AuditMixin -> ValidationMixin -> WorkflowBase -> object
    pipeline -> audit -> validation -> base execution
    Rejected invalid balance: balance must be greater than zero

The exact error text and output formatting are part of the demonstration.

## 5. Other language comparisons

### JavaScript

JavaScript uses a prototype chain and supports getter/setter property descriptors through Object.defineProperty. JavaScript classes have single class inheritance, so mixins are generally composed rather than resolved through Python's C3 algorithm.

### C++17

C++ uses an explicit inheritance graph and virtual dispatch. Virtual inheritance can share a common base subobject in a diamond hierarchy. Accessor methods provide controlled reads and writes, but are not Python descriptors.

### Java 17

Java resolves overridden instance methods through the class hierarchy and supports interface default methods. Getter and setter methods can protect class invariants. Java does not have Python's descriptor protocol.

### PostgreSQL

The SQL file models method candidates with an explicit precedence rank and selects the first candidate using ROW_NUMBER(). A CHECK constraint enforces positive balance values. These are relational analogies, not Python MRO or descriptors.

## 6. Execution instructions

| File | Command |
|---|---|
| Python | python day_108_method_resolution_order_and_descriptors.py |
| JavaScript | node day_108_method_resolution_order_and_descriptors.js |
| C++17 | g++ -std=c++17 -Wall -Wextra -pedantic day_108_method_resolution_order_and_descriptors.cpp -o day108 |
| Java 17 | javac day_108_method_resolution_order_and_descriptors.java |
| PostgreSQL | psql -U postgres -d postgres -f day_108_method_resolution_order_and_descriptors.sql |

Run the compiled C++ program with ./day108. Run the Java class using its generated class name.

## 7. Validation and edge cases

The code checks:

- MRO order and cooperative method execution.
- Independent descriptor values for different instances.
- Numeric type validation.
- Rejection of non-positive balances.
- Preservation of the previous valid balance after a failed update.

For production code, consider how descriptors behave with inheritance, class-level access, deletion, slots, and mutable values.

## 8. Complexity

MRO calculation is performed when Python creates a class, not on every normal method call. Attribute lookup follows the established MRO and descriptor rules. The descriptor example performs a constant number of attribute operations, so each read or write is effectively O(1) for this small object.

## 9. Learning outcomes

After completing Day 108, you should be able to inspect a Python class's MRO, explain the role of super(), design a cooperative mixin, implement a data descriptor, and distinguish Python's object model from inheritance and property mechanisms in other languages.
