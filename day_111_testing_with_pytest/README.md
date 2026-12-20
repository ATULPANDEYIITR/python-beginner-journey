# Day 111: Testing with pytest

## 1. Learning objective

pytest is a widely used Python testing framework. It discovers tests automatically, provides concise assertions, supports reusable fixtures, allows parameterised cases, and integrates with tools such as coverage and continuous integration.

Install it in your project environment:

    python -m pip install pytest

Run the tests:

    python -m pytest -v day_111_testing_with_pytest.py

## 2. Test discovery

pytest normally discovers files named test_*.py or *_test.py and functions or methods whose names begin with test. This repository retains the day-based filename, so the command explicitly names the file.

The framework can run one test, one file, a directory, or the complete test suite. The -v option displays individual test names.

## 3. Fixtures

A fixture prepares reusable test data or resources. The sample_user fixture creates a fresh dictionary for every test that requests it.

Fixtures are useful for:

- Creating example objects.
- Preparing database records.
- Creating temporary files.
- Starting local services.
- Supplying fake dependencies.
- Cleaning up resources after a test.

Use fixture scope carefully. Function-scoped fixtures provide stronger isolation, while module or session scope can reduce expensive setup work.

## 4. Parameterised tests

@pytest.mark.parametrize runs the same test function with several input and expected-output pairs. The username example verifies normal values, whitespace trimming, and case conversion.

The invalid-input test checks empty strings and internal spaces. Parameterisation reduces repeated test code and makes edge cases visible.

## 5. Temporary paths and monkeypatching

The tmp_path fixture provides a unique temporary directory for a test. It prevents tests from writing to a developer's working files.

monkeypatch can replace environment variables, attributes, or functions and automatically restore them after the test. In the example, the fetcher is injected directly, which is a simple alternative to patching a global dependency.

A fake dependency keeps a unit test deterministic and prevents real network access.

## 6. Implementation comparisons

### Python

The Python file uses pytest fixtures, parameterisation, tmp_path, and pytest.raises. It is the main executable pytest demonstration.

### JavaScript

The JavaScript file uses Node's built-in test runner, nested tests, temporary directories, and injected fake functions.

### C++17

The C++ file uses parameter data and an injected std::function. Frameworks such as GoogleTest and Catch2 provide richer fixture and parameterisation APIs.

### Java 17

The Java example uses parameter data and an injected interface. JUnit 5 provides @ParameterizedTest, @MethodSource, @BeforeEach, @TempDir, and Mockito integration.

### PostgreSQL

The SQL file creates temporary fixture tables, validates parameterised rows, and tests constraint failures.

## 7. Expected behaviour

A successful pytest run ends with a summary in which all collected tests pass. If a test fails, pytest displays the test name, assertion details, and traceback.

Do not suppress failures or convert every exception into a pass. Expected exceptions should be asserted explicitly with pytest.raises.

## 8. Practical testing guidance

- Keep each test focused on one behaviour.
- Give test names that describe the expected behaviour.
- Avoid depending on the order in which tests run.
- Use fixtures to make setup and cleanup consistent.
- Use fakes for slow or external dependencies.
- Test boundary and invalid inputs.
- Keep tests deterministic.
- Add integration tests for real database and API boundaries.

pytest is not a substitute for choosing good test cases. A test framework can execute checks, but the developer must decide which behaviours and risks should be covered.

## 9. Learning outcomes

After Day 111, you should be able to install and run pytest, write discovered tests, use fixtures, parameterise scenarios, work with temporary directories, fake a dependency, and read pytest failure output.
