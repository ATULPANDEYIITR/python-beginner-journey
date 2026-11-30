# Practice: Object-Oriented Programming

## 1. Project Description

This project implements an object-oriented Library Management System using Python, JavaScript, C++17, Java 17, and PostgreSQL.

The system manages books, members, borrowing operations, returns, overdue loans, fines, notifications, and reporting.

The implementations demonstrate how object-oriented principles organize software around objects that combine state, behavior, and well-defined responsibilities.

The library domain provides realistic relationships between independent entities:

- A book maintains its inventory.
- A member follows a borrowing policy.
- A student and faculty member implement different borrowing rules.
- A loan represents a borrowing relationship.
- A notification service communicates application events.
- A repository manages domain objects.
- A library service coordinates business operations.

## 2. Learning Objectives

The implementations cover the following object-oriented concepts.

| Concept | Application |
|---|---|
| Class | Book, Member, Student, Faculty, Loan |
| Object | Individual books, members, and loans |
| Encapsulation | Private inventory and member attributes |
| Abstraction | Abstract Member and NotificationService contracts |
| Inheritance | Student and Faculty inherit from Member |
| Polymorphism | Different fine and borrowing policies |
| Composition | Loan connects a book and a member |
| Association | Relationships between library entities |
| Aggregation | Repository collections of independent objects |
| Constructor | Validated object initialization |
| Method overriding | Specialized member behavior |
| Interfaces | Notification and repository contracts |
| Exception handling | Invalid operations and missing resources |
| Generics | Java repository abstraction |
| Records | Immutable Java reporting data |
| Collections | Lists, maps, sets, and dictionaries |
| Persistence | PostgreSQL relational storage |
| Dependency injection | Notification services passed to application services |

## 3. Object-Oriented Design

### 3.1 Classes and Objects

A class defines the structure and behavior of an object.

For example, the `Book` class defines:

- Book identifier
- Title
- Author
- Category
- Total copies
- Available copies

An individual book is an instance of this class.

The distinction is important:

- Class: A definition of structure and behavior.
- Object: A particular instance created from that definition.
- Attribute: Data maintained by an object.
- Method: An operation performed by an object.

The implementations create multiple book objects with independent inventory states.

### 3.2 Encapsulation

Encapsulation protects internal object state from uncontrolled modification.

The book inventory is maintained using private attributes.

The available-copy count cannot be modified through an ordinary public assignment operation.

Instead, the object exposes two controlled operations:

- `borrow()`
- `returnCopy()`

The borrowing operation decreases available inventory only when a copy exists.

The return operation increases inventory only when the available count is below the total number of copies.

This prevents invalid states such as negative inventory or more available copies than physically exist.

Language implementations:

| Language | Encapsulation mechanism |
|---|---|
| Python | Private-by-convention attributes and properties |
| JavaScript | Private class fields using `#` |
| C++17 | `private` access specifiers |
| Java 17 | `private` fields and public methods |
| PostgreSQL | Constraints and controlled database operations |

Python's underscore convention does not provide the same strict access restriction as Java or C++. JavaScript private fields provide language-enforced access restrictions.

### 3.3 Abstraction

Abstraction exposes essential behavior without requiring consumers to understand implementation details.

The `Member` abstraction defines three policy operations:

- `borrowingLimit()`
- `loanPeriod()`
- `finePerDay()`

The specific implementation depends on the member category.

The application service can operate on the abstract member type rather than depending on a particular subclass.

Python uses `ABC` and `abstractmethod`.

C++17 uses pure virtual functions.

Java uses abstract classes and interfaces.

JavaScript uses a base-class contract enforced through runtime errors because JavaScript does not provide native abstract classes.

### 3.4 Inheritance

Inheritance allows specialized classes to reuse and extend the behavior of an existing class.

The project implements:

Member
- Student
- Faculty

| Property | Student | Faculty |
|---|---:|---:|
| Borrowing limit | 3 | 10 |
| Loan period | 14 days | 30 days |
| Daily fine | 1.00 | 0.50 |

The subclasses inherit member identity and validation behavior.

They provide specialized borrowing policies.

This avoids maintaining separate, duplicated member-management implementations.

### 3.5 Polymorphism

Polymorphism allows different object types to respond to the same method call using their own implementations.

For example, the application invokes:

`calculateFine(overdueDays)`

The actual result depends on the member object.

For five overdue days:

| Member | Calculation | Fine |
|---|---|---:|
| Student | 5 × 1.00 | 5.00 |
| Faculty | 5 × 0.50 | 2.50 |

The service does not need separate fine-calculation branches for students and faculty members.

This is runtime polymorphism through method overriding.

Notification services demonstrate another form of polymorphism.

`ConsoleNotification`, `AuditNotification`, and their language equivalents implement a common notification contract.

The application can change notification behavior without redesigning borrowing logic.

### 3.6 Composition

Composition models relationships between objects.

A loan contains:

- Loan identifier
- Book identifier
- Member identifier
- Borrowing date
- Due date
- Return date
- Loan status

The loan represents a specific borrowing event.

A book and a member can exist independently of an individual loan.

This distinction matters because deleting or completing a loan must not imply that the corresponding book or member ceases to exist.

The database represents this relationship through foreign keys.

## 4. Domain Model

The principal domain relationships are:

LibraryService
- BookRepository
- MemberRepository
- LoanRepository
- NotificationService

BookRepository
- Book objects

MemberRepository
- Member objects

LoanRepository
- Loan objects

Member
- Student
- Faculty

Loan
- References a Book
- References a Member

LibraryService
- Validates borrowing eligibility
- Creates loans
- Coordinates inventory changes
- Processes returns
- Calculates fines
- Generates reports

The service coordinates the domain objects rather than allowing arbitrary application components to modify their internal state.

## 5. Object Responsibilities

| Class | Responsibility |
|---|---|
| Book | Maintain book identity and inventory |
| Member | Define common member behavior |
| Student | Implement student borrowing policies |
| Faculty | Implement faculty borrowing policies |
| Loan | Represent a borrowing lifecycle |
| NotificationService | Define notification behavior |
| Repository | Store and retrieve domain entities |
| LibraryService | Coordinate business operations |
| ReportService | Export application reports |

This separation reduces coupling.

For example, changing the notification implementation should not require changing the book inventory model.

Similarly, changing the student fine policy should not require rewriting the repository.

## 6. Application Workflow

### 6.1 Book Registration

A book is constructed with its identity, category, and inventory.

Validation rejects:

- Empty identifiers
- Empty titles
- Empty authors
- Negative copy counts
- Invalid categories

Duplicate identifiers are rejected by repositories.

### 6.2 Member Registration

A member is constructed with an identifier, name, and email address.

The system validates member information before storing the object.

Student and faculty objects receive different borrowing policies through inheritance.

### 6.3 Borrowing

The borrowing workflow follows these operations:

1. Retrieve the member.
2. Retrieve the book.
3. Count the member's active loans.
4. Check the borrowing limit.
5. Check available inventory.
6. Calculate the due date.
7. Create a loan.
8. Decrease book inventory.
9. Store the loan.
10. Send a notification.

The application validates business rules before changing inventory.

The C++ and Java implementations include compensation for selected failures during repository insertion.

The JavaScript implementation publishes an event after the borrowing operation succeeds.

The SQL implementation uses transactions, row locks, constraints, and triggers to protect persistent state.

### 6.4 Returning a Book

The return workflow:

1. Retrieve the loan.
2. Verify that the loan is active.
3. Retrieve the member and book.
4. Validate the return date.
5. Calculate overdue days.
6. Calculate the member-specific fine.
7. Restore available inventory.
8. Change the loan status.
9. Record the return notification.

A returned loan cannot be returned again.

The status transition is:

ACTIVE → RETURNED

A loan cannot be reopened through the implemented domain operations.

### 6.5 Overdue Processing

An active loan becomes overdue when the current date is later than its due date.

The overdue calculation is:

`Overdue Days = Current Date - Due Date`

The result cannot be negative.

A returned loan uses its actual return date when calculating the final overdue period.

## 7. Important Object-Oriented Design Patterns

### 7.1 Repository Pattern

The repository separates object storage from business operations.

The project uses separate repositories for books, members, and loans.

The repository provides controlled operations for:

- Saving objects
- Retrieving objects
- Listing objects
- Finding active loans
- Searching overdue loans

The Java implementation also defines a generic `Repository<T>` interface.

This allows different repository implementations to follow the same contract.

### 7.2 Service Layer

`LibraryService` coordinates business operations.

It is responsible for validating relationships between objects.

For example, a book cannot be borrowed without checking the member's borrowing capacity.

The service layer prevents business rules from being distributed across unrelated application components.

### 7.3 Strategy Pattern

Notification implementations provide interchangeable behavior through a common contract.

A console notification strategy can be replaced by an audit notification strategy without changing the borrowing workflow.

The same principle can be extended to payment services, authentication methods, and external messaging systems.

### 7.4 Dependency Injection

The notification service is supplied to the library service through its constructor.

This is constructor-based dependency injection.

The service depends on an abstraction rather than constructing a particular notification implementation internally.

Benefits include:

- Reduced coupling
- Easier testing
- Replaceable implementations
- Improved maintainability

## 8. Language-Specific Implementation Decisions

### 8.1 Python

The Python implementation uses:

| Feature | Application |
|---|---|
| `dataclass` | Member and Loan data structures |
| `Enum` | Categories and loan states |
| `ABC` | Abstract Member and NotificationService |
| `@property` | Controlled attribute access |
| Dictionaries | Repository storage |
| Lists | Search and overdue results |
| Custom exceptions | Domain-specific failures |
| Type hints | Explicit method contracts |
| `pathlib` | Report file handling |
| `json` | Structured report export |
| Assertions | Basic verification |
| Logging | Application diagnostics |

Python's dynamic nature makes it suitable for experimenting with object behavior and service workflows.

### 8.2 JavaScript

The JavaScript implementation uses:

| Feature | Application |
|---|---|
| Classes | Domain objects |
| Private fields | Inventory encapsulation |
| Inheritance | Student and Faculty |
| Maps | Repository storage |
| Sets | Available as a collection alternative |
| EventEmitter | Event-driven notifications |
| Promises | Asynchronous operations |
| Async/await | File export and service operations |
| Object.freeze | Immutable event payloads |
| Custom errors | Domain failure handling |
| JSON | Report serialization |

The event-driven architecture separates successful domain operations from their event consumers.

The implementation uses Node.js built-in modules and does not require third-party npm packages.

### 8.3 C++17

The C++ implementation emphasizes explicit object ownership and runtime polymorphism.

It uses:

- Classes and structures
- Abstract base classes
- Virtual functions
- Method overriding
- STL maps
- STL vectors
- `unique_ptr`
- `optional`
- References
- Custom exceptions
- Assertions

`unique_ptr` provides automatic memory management for repository-owned book and member objects.

The virtual destructor in the abstract `Member` class supports safe destruction through base-class pointers.

The implementation uses ordered maps for predictable key ordering and logarithmic lookup.

### 8.4 Java 17

The Java implementation uses enterprise-oriented domain modeling.

Important features include:

- Abstract classes
- Interfaces
- Final classes
- Records
- Generics
- Streams
- Optional values
- Immutable collection views
- Constructor injection
- Custom exceptions
- UUID-based loan identifiers
- Synchronization around critical service operations

The `LibraryReport` record represents immutable reporting data.

The generic repository interface defines a consistent persistence contract.

`Optional<T>` makes missing-resource handling explicit.

Java's static type system helps identify incompatible operations during compilation.

### 8.5 PostgreSQL

The SQL implementation models persistent domain relationships.

It uses:

- A dedicated schema
- Enumerated types
- Primary keys
- Foreign keys
- Unique constraints
- Check constraints
- Partial indexes
- Functions
- Procedures
- Triggers
- Views
- Common table expressions
- Transactions
- Row-level locking

The database is not a direct replacement for the in-memory object model.

It stores the persistent state and enforces relational integrity.

Member-specific policies are stored as database attributes and evaluated through SQL functions.

## 9. Database Architecture

The relational model contains five principal tables.

| Table | Purpose |
|---|---|
| `members` | Member identity and borrowing policy |
| `books` | Book identity and inventory |
| `loans` | Borrowing and return records |
| `loan_notifications` | Notification audit records |
| PostgreSQL enum types | Controlled domain states |

The principal relationships are:

- One member can have multiple loans.
- One book can appear in multiple loan records.
- Each loan references exactly one member.
- Each loan references exactly one book.
- Each loan can have multiple notification records.

Foreign keys prevent loans from referencing nonexistent books or members.

Check constraints prevent invalid inventory and inconsistent loan states.

Partial indexes improve queries involving active loans and overdue records.

## 10. Database Integrity and Transaction Management

### 10.1 Inventory Integrity

The database enforces:

`0 <= available_copies <= total_copies`

The borrowing trigger locks the relevant book row before reducing inventory.

This helps prevent concurrent transactions from borrowing more copies than are available.

### 10.2 Borrowing Limits

The borrowing trigger locks the member row before counting active loans.

This serializes borrowing-limit checks for the same member.

Without suitable locking, concurrent transactions could independently observe the same available borrowing capacity.

### 10.3 Return Integrity

The return trigger restores inventory when a loan changes from `ACTIVE` to `RETURNED`.

The database transaction ensures that the loan transition, inventory update, and notification insertion succeed or fail together.

### 10.4 Referential Integrity

Foreign keys prevent deletion or modification operations that would create invalid references.

The database therefore maintains relationships independently of application-level validation.

## 11. Validation and Failure Scenarios

The implementations demonstrate several failure conditions.

| Failure | Expected behavior |
|---|---|
| Duplicate book identifier | Reject registration |
| Empty book title | Reject construction |
| Negative inventory | Reject operation |
| Missing member | Raise lookup exception |
| Missing book | Raise lookup exception |
| No available copies | Reject borrowing |
| Borrowing limit exceeded | Reject borrowing |
| Negative overdue days | Reject fine calculation |
| Invalid return date | Reject return |
| Duplicate return | Reject state transition |
| Invalid email | Reject member creation |
| Invalid category | Reject construction |
| Duplicate loan identifier | Reject repository insertion |

Validation occurs at different layers.

- Constructor validation protects object initialization.
- Domain methods protect object state.
- Service validation protects business workflows.
- Repository validation protects identity uniqueness.
- Database constraints protect persistent data.

Multiple layers are necessary because application-level validation alone cannot guarantee database integrity.

## 12. Object State Management

Objects change state through controlled operations.

Book inventory:

- Available copies decrease when a book is borrowed.
- Available copies increase when a book is returned.

Loan lifecycle:

- A new loan begins in `ACTIVE`.
- A successful return changes it to `RETURNED`.

Member objects maintain stable identity and borrowing policy.

The application does not expose arbitrary setters for important state transitions.

This reduces the possibility of invalid combinations of object attributes.

## 13. Performance Considerations

The implementations use different data structures according to their requirements.

| Operation | Data structure | Expected complexity |
|---|---|---|
| Python repository lookup | Dictionary | Average O(1) |
| JavaScript repository lookup | Map | Average O(1) |
| C++ repository lookup | Ordered map | O(log n) |
| Java repository lookup | HashMap | Average O(1) |
| SQL primary-key lookup | B-tree index | O(log n) |
| Search across books | Collection filtering | O(n) |
| Active-loan counting | Collection filtering | O(n) without an index |
| SQL overdue retrieval | Partial index | Index-dependent |

The C++ implementation prioritizes predictable ordered lookup.

The Python, JavaScript, and Java implementations use hash-based structures for efficient identifier access.

The SQL implementation uses partial indexes for frequently queried active-loan records.

For larger production systems, frequently accessed aggregate information could be maintained through carefully designed counters or materialized views.

## 14. Security Considerations

The project demonstrates several security-related design principles.

- Validate external identifiers and input values.
- Keep internal state private.
- Reject invalid state transitions.
- Use parameterized database operations in application integrations.
- Enforce foreign keys and database constraints.
- Avoid exposing internal exception details to public clients.
- Protect report files with appropriate operating-system permissions.
- Record important domain events.
- Apply appropriate database roles and permissions.
- Use transactions for multi-step state changes.

The examples use in-memory repositories in the programming-language implementations.

They are educational domain models, not complete authenticated multi-user web applications.

The SQL schema demonstrates integrity enforcement but does not establish a complete production authorization model.

## 15. Important Distinctions

### Class vs Object

A class defines a reusable structure.

An object is an instance with its own state.

### Encapsulation vs Abstraction

Encapsulation protects internal state.

Abstraction exposes essential behavior through a controlled contract.

### Inheritance vs Composition

Inheritance establishes an is-a relationship.

Composition establishes a has-a relationship.

A student is a member.

A loan references a book and a member.

### Overloading vs Overriding

Overloading uses the same method name with different parameter signatures.

Overriding replaces inherited behavior in a subclass.

The implementations primarily demonstrate overriding.

### Interface vs Abstract Class

An interface defines a behavioral contract.

An abstract class can define shared state, constructors, and partially implemented behavior.

Java and C++ demonstrate these distinctions explicitly.

### Association vs Aggregation vs Composition

Association represents a general relationship between objects.

Aggregation represents a whole-part relationship where the parts can exist independently.

Composition represents stronger ownership or lifecycle relationships.

The library repository aggregates independently created book and member objects.

The loan records a relationship between a member and a book without owning either entity.

## 16. Testing Strategy

The implementations include executable checks for important domain behavior.

| Test | Expected result |
|---|---|
| Create valid book | Successful |
| Create valid student | Successful |
| Create valid faculty member | Successful |
| Borrow available book | Active loan created |
| Return on due date | Zero fine |
| Return five days late as student | Fine of 5.00 |
| Return five days late as faculty | Fine of 2.50 |
| Borrow unavailable book | Rejected |
| Exceed borrowing limit | Rejected |
| Return completed loan again | Rejected |
| Retrieve unknown member | Rejected |

The sample application uses 30 November 2026 as its reference date.

The dates are fixed to make execution reproducible.

Production applications should obtain dates from an injected clock or a trusted time source to make date-dependent behavior easier to test.

## 17. Execution Requirements

### Python

Requirements:

- Python 3.10 or later
- Standard library only

The application creates `library_report.json` in the current working directory.

### JavaScript

Requirements:

- Node.js 18 or later
- Built-in Node.js modules only

The application creates `library_report_js.json`.

### C++17

Requirements:

- C++17-compatible compiler
- Standard library
- POSIX-compatible `timegm` implementation for the date utility

The program can be compiled using GCC or Clang on a compatible platform.

### Java 17

Requirements:

- JDK 17
- No external dependencies

The public application class is `OOPPractice`.

### PostgreSQL

Requirements:

- PostgreSQL 15 or later
- Permission to create a schema, types, tables, functions, procedures, and triggers

The SQL script creates the `oop_library` schema and inserts reproducible sample data.

The database statements are enclosed in a transaction.

## 18. Practical Limitations

These implementations are designed to demonstrate object-oriented programming and domain modeling.

They do not implement:

- A graphical user interface
- A complete REST API
- User authentication
- Role-based application authorization
- Payment processing
- Distributed locking
- External email delivery
- Physical barcode scanning
- Multi-branch inventory
- Reservation queues
- Production-grade distributed transactions

The in-memory implementations do not provide persistent storage across application restarts.

The PostgreSQL implementation provides persistence and database-level integrity, but a production deployment would still require an application integration layer, authentication, authorization, operational monitoring, and database migration management.

The examples also use a simplified fine policy and a fixed member classification.

These design choices keep the focus on object-oriented concepts, relationships, behavior, state management, and maintainable software structure.
