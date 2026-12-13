# Python Object Model

## 1. Overview

The Python Object Model defines how Python represents, creates, stores, manages, and interacts with objects.

In Python, almost everything is an object, including:

- Integers and strings
- Lists, tuples, and dictionaries
- Functions and methods
- Classes and instances
- Modules and exceptions
- Types and metaclasses

Every object has three fundamental characteristics:

1. Identity: Identifies a particular object during its lifetime.
2. Type: Determines the object's behavior and supported operations.
3. Value: Represents the data associated with the object.

The Python implementation demonstrates these concepts through a product-management example.

## 2. Problem Statement

Implement an object-oriented system that demonstrates the underlying object model and its major features.

The implementation must support:

- Creating classes and instances.
- Managing instance and class attributes.
- Checking object identity and equality.
- Implementing inheritance and method overriding.
- Understanding method resolution order.
- Encapsulating data through properties.
- Implementing descriptors.
- Overloading operators through special methods.
- Creating class methods and static methods.
- Dynamically adding and deleting attributes.
- Implementing a custom metaclass.
- Inspecting object types and attributes.

The Python implementation is the primary demonstration. JavaScript, C++17, Java 17, and PostgreSQL provide independent implementations of corresponding object-oriented concepts.

## 3. Core Python Object Model

### 3.1 Objects

An object is an instance of a particular type.

Every Python object has:

- An identity accessible through id().
- A type accessible through type().
- A value determined by its data and behavior.

Example:

    number = 100
    print(type(number))
    print(id(number))

### 3.2 Classes and Instances

A class defines attributes and behavior.

An instance is an object created from a class.

Example:

    class Employee:
        def __init__(self, name):
            self.name = name

    employee = Employee("Alex")

The employee instance contains its own instance namespace.

### 3.3 Object Namespaces

Python objects can maintain attributes in different namespaces.

Important examples:

- Instance namespace: instance-specific attributes.
- Class namespace: attributes shared through class lookup.
- Built-in namespace: standard Python names.
- Module namespace: names defined within a module.

The __dict__ attribute exposes an object's writable instance namespace when supported.

### 3.4 Identity and Equality

Identity checks whether two references point to the same object.

Equality checks whether two objects should be considered equivalent.

Operators:

- is: identity comparison.
- ==: equality comparison.

The example overrides __eq__() and __hash__() to define value-based equality and consistent hashing.

### 3.5 Inheritance

Inheritance allows a class to reuse and extend another class.

The implementation defines:

- Entity: base class.
- Product: specialized entity.
- DiscountedProduct: specialized product.

The super() function accesses behavior from the parent class.

### 3.6 Method Resolution Order

Python uses the C3 linearization algorithm to determine the order in which classes are searched for inherited methods.

Inspect the method resolution order with:

    print(DiscountedProduct.__mro__)

This is particularly important in multiple inheritance.

### 3.7 Encapsulation and Properties

Python supports controlled attribute access through properties.

The @property decorator provides getter behavior.

The setter validates values before updating internal state.

The implementation uses this mechanism to prevent invalid product prices.

### 3.8 Descriptor Protocol

Descriptors customize attribute access.

The principal descriptor methods are:

- __get__()
- __set__()
- __delete__()

The PositiveValue descriptor validates numeric values and stores them under an internal attribute name.

The __set_name__() method automatically receives the attribute name during class creation.

### 3.9 Special Methods

Special methods define how objects interact with Python language operations.

The implementation uses:

| Method | Purpose |
|---|---|
| __init__ | Initialize an instance |
| __repr__ | Developer representation |
| __str__ | Human-readable representation |
| __eq__ | Equality comparison |
| __hash__ | Hash calculation |
| __add__ | Addition |
| __lt__ | Less-than comparison |
| __get__ | Descriptor access |
| __set__ | Descriptor assignment |
| __set_name__ | Descriptor initialization |

### 3.10 Class Methods and Static Methods

Class methods receive the class as their first argument through cls.

Static methods do not automatically receive an instance or class reference.

The implementation uses a class method as an alternative product constructor and a static method to expose the currency identifier.

### 3.11 Metaclasses

A metaclass determines how classes themselves are created.

The standard metaclass is type.

The custom ProductMeta class demonstrates how class creation can be customized by overriding __new__().

### 3.12 Reflection and Introspection

Python provides built-in tools for examining objects at runtime.

Important functions and attributes include:

- type()
- isinstance()
- issubclass()
- id()
- dir()
- vars()
- hasattr()
- getattr()
- setattr()
- delattr()
- __dict__
- __mro__

## 4. Implementation Architecture

### Python

The Python implementation uses:

- Classes for object definitions.
- Inheritance for specialization.
- Properties and descriptors for validation.
- Special methods for operator behavior.
- Metaclasses for class creation.
- Runtime introspection for object inspection.

It uses only Python standard-library functionality.

### JavaScript

The JavaScript implementation uses:

- ES6 classes.
- Prototype-based inheritance.
- Private class fields.
- Getters and setters.
- Static methods.
- Symbols.
- Reflect.
- Object.defineProperty().

JavaScript objects use prototype delegation rather than Python's attribute lookup and method resolution mechanisms.

### C++17

The C++ implementation uses:

- Classes and access specifiers.
- Constructors and destructors.
- Virtual functions.
- Inheritance.
- Operator overloading.
- Copy and move semantics.
- RTTI.
- unique_ptr for ownership management.

C++ uses static types and explicit object lifetime management.

### Java 17

The Java implementation uses:

- Classes and interfaces.
- Access modifiers.
- Constructors.
- Inheritance.
- Method overriding.
- Polymorphism.
- Static and final members.
- equals() and hashCode().
- Reflection.

Java uses a class-based object model with garbage-collected object memory.

### PostgreSQL

PostgreSQL does not implement Python's runtime object model.

The SQL implementation models corresponding concepts using:

- Composite types.
- Domains.
- Relational tables.
- Foreign keys.
- Constraints.
- Functions.
- JSONB.
- Views.
- Database catalog introspection.

The base entity and specialized product tables represent a relational approach to inheritance and object specialization.

## 5. Execution Instructions

### 5.1 Python 3

Save the Python implementation as:

    python_object_model.py

Run:

    python python_object_model.py

No external packages are required.

### 5.2 JavaScript

Save the JavaScript implementation as:

    javascript_object_model.js

Run using Node.js:

    node javascript_object_model.js

Requires a Node.js version supporting modern ECMAScript classes and private fields.

### 5.3 C++17

Save the C++ implementation as:

    cpp_object_model.cpp

Compile:

    g++ -std=c++17 -Wall -Wextra -Wpedantic -O2 cpp_object_model.cpp -o cpp_object_model

Run:

    ./cpp_object_model

On Windows PowerShell:

    g++ -std=c++17 -Wall -Wextra -Wpedantic -O2 cpp_object_model.cpp -o cpp_object_model.exe
    .\cpp_object_model.exe

### 5.4 Java 17

Save the Java implementation as:

    Main.java

Compile:

    javac Main.java

Run:

    java Main

Requires JDK 17 or later.

### 5.5 PostgreSQL

Save the SQL implementation as:

    python_object_model.sql

Execute:

    psql -U postgres -d postgres -v ON_ERROR_STOP=1 -f python_object_model.sql

The script creates a dedicated schema named object_model_demo.

It drops and recreates that schema, so existing objects in that schema will be deleted.

Use a test database for initial execution.

## 6. Validation and Error Handling

The implementations include validation for the following cases:

| Validation | Expected behavior |
|---|---|
| Empty object name | Reject creation |
| Invalid price | Reject assignment or construction |
| Zero or negative price | Reject |
| Non-finite numeric values | Reject where applicable |
| Invalid discount | Reject values outside 0-100 |
| Invalid object type | Reject incompatible operations |
| Missing product | Report an error |
| Invalid JSON attributes | Reject non-object values |
| Invalid currency identifier | Reject malformed values |

Language-specific handling:

- Python uses custom exceptions and descriptor validation.
- JavaScript uses custom errors and private fields.
- C++17 uses standard exceptions and encapsulation.
- Java 17 uses runtime exceptions and access modifiers.
- PostgreSQL uses domains, constraints, foreign keys, and PL/pgSQL exceptions.

## 7. Expected Output

The Python implementation demonstrates:

1. Class and instance creation.
2. Object identity and equality.
3. Inheritance and method resolution order.
4. Descriptor-based validation.
5. Class and static methods.
6. Special methods.
7. Dynamic attributes.
8. Object registration.
9. Metaclass creation.
10. Introspection.

The other implementations demonstrate corresponding concepts using their native language features.

Exact memory addresses, object representations, compiler-generated type names, and instance counts may vary between executions.

## 8. Complexity Analysis

The following estimates describe the principal operations.

| Operation | Typical complexity |
|---|---|
| Object creation | O(1), excluding validation and allocation |
| Attribute lookup | O(1) average for dictionary lookup, with inheritance lookup overhead |
| Attribute assignment | O(1) average for dictionary-backed storage |
| Identity comparison | O(1) |
| Equality comparison | O(1) for the implemented name comparison |
| Hash calculation | O(1) for fixed-size fields |
| Inheritance lookup | Depends on the method resolution order |
| Registry insertion | Amortized O(1) |
| Iterating through n objects | O(n) |
| Sorting n products | O(n log n) |
| PostgreSQL indexed lookup | Typically O(log n) for B-tree indexes |

Actual performance depends on runtime implementation, memory allocation, data size, indexing, and workload.

## 9. Technical Considerations

### 9.1 Python Memory Management

Python objects are managed by the runtime.

CPython primarily uses reference counting and supplements it with cyclic garbage collection.

An object's id() is unique during its lifetime, but should not be treated as a permanent identifier.

### 9.2 Attribute Lookup

Python attribute access can involve:

- Data descriptors.
- Instance attributes.
- Non-data descriptors.
- Class attributes.
- Parent class attributes.
- Custom attribute access methods.

The descriptor protocol is an important part of Python's object model.

### 9.3 Equality and Hashing

Objects implementing custom equality should implement compatible hashing when they are intended for use as dictionary keys or set members.

Equal objects must produce equal hash values.

The Python Product implementation follows this rule.

### 9.4 Mutable Objects

Changing an object's attributes after using it as a dictionary key can create correctness problems if those attributes participate in hashing.

Production systems should generally use immutable identity fields for hashable domain objects.

### 9.5 Security

Object-oriented systems should consider:

- Input validation.
- Controlled attribute modification.
- Avoiding unsafe deserialization.
- Avoiding untrusted dynamic code execution.
- Limiting reflection where appropriate.
- Enforcing database constraints.
- Applying least-privilege database permissions.

Python's naming conventions and properties provide controlled access patterns, not absolute security boundaries.

JavaScript private fields provide stronger language-enforced access restrictions.

C++ access specifiers provide compile-time access control.

Java access modifiers provide class and package access boundaries.

PostgreSQL permissions provide database-level access control.

### 9.6 Language Differences

| Feature | Python | JavaScript | C++17 | Java 17 |
|---|---|---|---|---|
| Primary object model | Type-based | Prototype-based | Class-based | Class-based |
| Multiple inheritance | Yes | Prototype delegation | Yes | No |
| Runtime reflection | Extensive | Extensive | RTTI and type traits | Extensive |
| Operator overloading | Yes | No general custom operators | Yes | No general custom operators |
| Garbage collection | Runtime-dependent | Runtime-managed | No mandatory GC | Runtime-managed |
| Descriptors | Yes | Property descriptors | No direct equivalent | No direct equivalent |
| Metaclasses | Yes | No direct equivalent | No direct equivalent | No direct equivalent |
| Explicit memory management | No normal manual management | No normal manual management | Yes | No normal manual management |

## 10. Learning Outcomes

After completing this implementation, the learner should understand:

1. How Python represents objects.
2. The relationship between classes and instances.
3. Object identity, types, and values.
4. How namespaces and attributes work.
5. How inheritance and MRO control method lookup.
6. How descriptors customize attribute access.
7. How special methods integrate objects with language operations.
8. How metaclasses customize class creation.
9. How runtime introspection works.
10. How object-oriented concepts differ across programming languages.

## 11. Recommended Experiments

Run the following experiments after executing the Python implementation:

1. Create two products with identical values and compare `is` with `==`.
2. Inspect `Product.__dict__` and `first.__dict__`.
3. Add a new attribute to an existing product.
4. Override `describe()` in another subclass.
5. Inspect `DiscountedProduct.__mro__`.
6. Create a descriptor that validates a percentage.
7. Implement `__mul__()` for product quantity calculations.
8. Add a custom `__iter__()` method to an inventory class.
9. Implement a metaclass that automatically registers subclasses.
10. Compare Python descriptors with JavaScript property descriptors.

## 12. Final Technical Scope

This project provides independent executable demonstrations of object-oriented programming and runtime object behavior.

The Python implementation focuses on the actual Python Object Model, including descriptors, MRO, special methods, and metaclasses.

The remaining implementations demonstrate corresponding concepts through native language mechanisms rather than attempting to reproduce Python-specific runtime internals.

The PostgreSQL implementation models object-oriented data structures and behavior using relational database features.
