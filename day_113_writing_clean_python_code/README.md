# Day 113: Writing Clean Python Code

## 1. Learning objective

Clean code is code that another developer can read, understand, test, and safely change. It is not simply short code. Good code communicates its purpose through names, structure, types, and small units of behaviour.

The examples build an expense summary while keeping data validation, calculations, and formatting separate.

## 2. Core practices

### Use meaningful names

Names such as total_expenses and amount_by_category communicate purpose more clearly than x, tmp, or do_work. Use a consistent naming style for each language.

### Keep functions focused

A function should have one clear responsibility. The example separates record validation, total calculation, category aggregation, and report formatting.

### Validate at boundaries

External input should be validated before it becomes trusted application data. The expense constructor rejects missing descriptions, missing categories, malformed amounts, and non-positive values.

### Prefer immutable domain values

The Python dataclass is frozen, the Java record is immutable, and the JavaScript object is frozen. Immutability reduces accidental changes and makes data flow easier to understand.

### Separate logic from I/O

Calculations return values instead of printing them. The entry point decides when and where to display the report. This makes the calculation functions easier to unit test.

### Use suitable numeric types

Financial values should not rely on binary floating-point equality. Python uses Decimal, Java uses BigDecimal, and the C++ example stores integer cents. SQL uses NUMERIC.

## 3. Readability and maintainability

Readable code generally has:

- Small functions with explicit inputs and outputs.
- Consistent formatting and indentation.
- Clear error messages.
- Type hints or strong data contracts.
- Limited shared mutable state.
- No unnecessary duplication.
- Comments that explain intent or a non-obvious decision.
- Tests for expected behaviour and failure cases.

Comments should not merely repeat the next line. Update or remove comments when behaviour changes.

## 4. Error handling

The parser rejects invalid data early. It raises a specific error instead of returning a partially valid object.

Avoid catching every exception and returning a default value. A default can hide data corruption or a genuine application failure. Translate exceptions only when the caller can take a meaningful action.

## 5. Implementation details

### Python

The Python code uses a frozen dataclass, type annotations, Decimal, pure calculations, and a separate report formatter.

### JavaScript

The JavaScript code validates inputs, freezes domain objects, and keeps aggregation separate from formatting.

### C++17

The C++ version stores monetary amounts in integer cents to avoid floating-point rounding in the example. It uses const references for read-only inputs and throws clear exceptions for invalid records.

### Java 17

The Java version uses a record, BigDecimal, and small static methods. BigDecimal is preferable to double for decimal currency values.

### PostgreSQL

The SQL version uses named constraints, non-null columns, checks, and a staged CTE query.

## 6. Run the examples

| Language | Command |
|---|---|
| Python | python day_113_writing_clean_python_code.py |
| JavaScript | node day_113_writing_clean_python_code.js |
| C++17 | g++ -std=c++17 -Wall -Wextra -pedantic day_113_writing_clean_python_code.cpp -o day113 |
| Java 17 | javac day_113_writing_clean_python_code.java, then java Day113WritingCleanPythonCode |
| PostgreSQL | psql -U postgres -d postgres -f day_113_writing_clean_python_code.sql |

## 7. Common code-quality problems

Long functions are hard to test and review. Duplicated validation rules drift over time. Global mutable state creates hidden dependencies. Vague exception handling hides defects. Deep nesting makes control flow difficult to follow. Overly clever expressions increase the effort required to maintain code.

Refactor gradually. First preserve the current behaviour with tests, then improve names and boundaries, and finally simplify the implementation.

## 8. Learning outcomes

After Day 113, you should be able to split a program into focused functions, validate input at clear boundaries, model data explicitly, separate calculations from presentation, select suitable numeric types, and make code easier to review and test.
