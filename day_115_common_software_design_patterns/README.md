# Day 115: Common Software Design Patterns

## 1. Learning objective

A design pattern is a reusable approach to a recurring software design problem. Patterns describe relationships and responsibilities. They are not code templates that must be applied to every program.

This lesson demonstrates four patterns using an invoice and notification example.

## 2. Strategy pattern

The Strategy pattern places interchangeable algorithms behind a common interface.

The example has three discount strategies: no discount, member discount, and seasonal discount. Invoice calculation receives a strategy rather than containing a large chain of conditions.

Use Strategy when behaviour changes independently from the object that uses it. Avoid it when there are only one or two trivial cases and a simple conditional is clearer.

## 3. Factory pattern

A Factory centralises object creation. The discount factory converts a strategy name into the correct strategy object and rejects unknown choices.

Factories are useful when construction is complex, involves configuration, or should be separated from business logic. A factory should not become an unnecessary layer around a simple constructor.

## 4. Observer pattern

The Observer pattern allows one publisher to notify several subscribers when an event occurs.

The EventBus publishes invoice.paid, and two subscribers record different reactions. This avoids making the invoice workflow depend directly on every notification or audit component.

For production systems, consider subscriber failures, duplicate delivery, event ordering, retries, and whether events must survive application restarts.

## 5. Adapter pattern

An Adapter converts one interface into another. The new application expects a send(recipient, message) method, while the legacy notifier offers send_sms(phone, text).

The adapter translates the new call into the legacy method without changing the old component.

Adapters are useful when integrating third-party libraries, older systems, or external APIs.

## 6. Implementations

### Python

The Python version uses a Protocol for the strategy contract, a factory function, a small event bus, and an adapter class.

### JavaScript

The JavaScript version uses classes, functions, Map, Set, and callbacks.

### C++17

The C++ version uses abstract interfaces, unique_ptr for strategy ownership, std::function for observers, and composition for the adapter.

### Java 17

The Java version uses interfaces, switch expressions, Consumer callbacks, and an adapter implementing the new Notifier contract.

### PostgreSQL

The SQL file models strategy configuration as rows and stores event subscriptions with an event outbox. This is a relational representation of the ideas, not a direct implementation of application-language classes.

## 7. Run the examples

| Language | Command |
|---|---|
| Python | python day_115_common_software_design_patterns.py |
| JavaScript | node day_115_common_software_design_patterns.js |
| C++17 | g++ -std=c++17 -Wall -Wextra -pedantic day_115_common_software_design_patterns.cpp -o day115 |
| Java 17 | javac day_115_common_software_design_patterns.java, then java Day115CommonSoftwareDesignPatterns |
| PostgreSQL | psql -U postgres -d postgres -f day_115_common_software_design_patterns.sql |

## 8. Pattern selection and trade-offs

A pattern introduces structure and can also introduce extra moving parts. Select one because a design problem exists, not because a pattern name is available.

A Strategy can make algorithms easier to extend but may create many small classes. Observer reduces direct coupling but can make event flow harder to trace. Factory centralises construction but should not hide unnecessary complexity. Adapter protects existing code from external interface changes but adds another object to maintain.

## 9. Learning outcomes

After Day 115, you should be able to recognise Strategy, Factory, Observer, and Adapter; explain the problem each solves; identify a suitable use case; and discuss the complexity each pattern introduces.
