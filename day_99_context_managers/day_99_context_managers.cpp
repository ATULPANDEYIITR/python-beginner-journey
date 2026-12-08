#include <algorithm>
#include <chrono>
#include <exception>
#include <functional>
#include <iostream>
#include <map>
#include <memory>
#include <mutex>
#include <optional>
#include <set>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

using namespace std;

// ============================================================
// 1. DOMAIN ERRORS
// ============================================================

class ResourceError : public runtime_error {
public:
    explicit ResourceError(const string& message)
        : runtime_error(message) {}
};

class TransactionError : public runtime_error {
public:
    explicit TransactionError(const string& message)
        : runtime_error(message) {}
};

// ============================================================
// 2. RESOURCE STATE
// ============================================================

enum class ResourceState {
    NEW,
    OPEN,
    CLOSED
};

class DatabaseConnection {
private:
    string name;
    ResourceState state = ResourceState::NEW;
    vector<string> operations;

public:
    explicit DatabaseConnection(string connectionName)
        : name(move(connectionName)) {
        if (name.empty()) {
            throw invalid_argument("Connection name cannot be empty");
        }
    }

    void open() {
        if (state != ResourceState::NEW) {
            throw ResourceError("Invalid connection transition");
        }

        state = ResourceState::OPEN;
        cout << "OPEN: " << name << '\n';
    }

    void execute(const string& operation) {
        if (state != ResourceState::OPEN) {
            throw ResourceError("Connection is not open");
        }

        if (operation.empty()) {
            throw invalid_argument("Operation cannot be empty");
        }

        operations.push_back(operation);
        cout << "EXECUTE: " << operation << '\n';
    }

    void close() noexcept {
        if (state == ResourceState::CLOSED) {
            return;
        }

        state = ResourceState::CLOSED;
        cout << "CLOSE: " << name << '\n';
    }

    ResourceState getState() const noexcept {
        return state;
    }

    const vector<string>& getOperations() const noexcept {
        return operations;
    }
};

// ============================================================
// 3. RAII CONTEXT MANAGER
// ============================================================

class ConnectionScope {
private:
    DatabaseConnection& connection;

public:
    explicit ConnectionScope(DatabaseConnection& resource)
        : connection(resource) {
        connection.open();
    }

    ConnectionScope(const ConnectionScope&) = delete;
    ConnectionScope& operator=(const ConnectionScope&) = delete;

    ConnectionScope(ConnectionScope&&) = delete;
    ConnectionScope& operator=(ConnectionScope&&) = delete;

    ~ConnectionScope() noexcept {
        connection.close();
    }

    DatabaseConnection& get() noexcept {
        return connection;
    }
};

// ============================================================
// 4. TRANSACTION WITH ROLLBACK
// ============================================================

class AccountStore {
private:
    map<string, long long> balances;

public:
    void addAccount(const string& account, long long balance) {
        if (account.empty() || balance < 0) {
            throw invalid_argument("Invalid account");
        }

        if (!balances.emplace(account, balance).second) {
            throw invalid_argument("Duplicate account");
        }
    }

    long long getBalance(const string& account) const {
        auto it = balances.find(account);

        if (it == balances.end()) {
            throw invalid_argument("Account does not exist");
        }

        return it->second;
    }

    void setBalance(const string& account, long long balance) {
        if (balance < 0) {
            throw invalid_argument("Negative balance");
        }

        auto it = balances.find(account);

        if (it == balances.end()) {
            throw invalid_argument("Account does not exist");
        }

        it->second = balance;
    }

    const map<string, long long>& data() const noexcept {
        return balances;
    }

    void restore(const map<string, long long>& snapshot) noexcept {
        balances.swap(const_cast<map<string, long long>&>(snapshot));
    }

    map<string, long long> snapshot() const {
        return balances;
    }
};

class TransactionScope {
private:
    AccountStore& store;
    map<string, long long> original;
    bool committed = false;

public:
    explicit TransactionScope(AccountStore& accountStore)
        : store(accountStore), original(accountStore.snapshot()) {}

    TransactionScope(const TransactionScope&) = delete;
    TransactionScope& operator=(const TransactionScope&) = delete;

    void transfer(
        const string& source,
        const string& destination,
        long long amount
    ) {
        if (committed) {
            throw TransactionError("Transaction is already committed");
        }

        if (amount <= 0) {
            throw invalid_argument("Transfer amount must be positive");
        }

        long long sourceBalance = store.getBalance(source);
        long long destinationBalance = store.getBalance(destination);

        if (sourceBalance < amount) {
            throw TransactionError("Insufficient funds");
        }

        if (destinationBalance >
            numeric_limits<long long>::max() - amount) {
            throw overflow_error("Destination balance overflow");
        }

        store.setBalance(source, sourceBalance - amount);
        store.setBalance(destination, destinationBalance + amount);
    }

    void commit() {
        if (committed) {
            throw TransactionError("Duplicate commit");
        }

        committed = true;
    }

    ~TransactionScope() noexcept {
        if (!committed) {
            try {
                // Restore the original state without allocating memory.
                store.restore(original);
            } catch (...) {
                // Destructors must not propagate exceptions.
                terminate();
            }
        }
    }
};

// ============================================================
// 5. GENERIC SCOPE GUARD
// ============================================================

class ScopeGuard {
private:
    function<void()> cleanup;
    bool active = true;

public:
    explicit ScopeGuard(function<void()> action)
        : cleanup(move(action)) {
        if (!cleanup) {
            throw invalid_argument("Cleanup action is required");
        }
    }

    ScopeGuard(const ScopeGuard&) = delete;
    ScopeGuard& operator=(const ScopeGuard&) = delete;

    ScopeGuard(ScopeGuard&& other) noexcept
        : cleanup(move(other.cleanup)), active(other.active) {
        other.active = false;
    }

    void release() noexcept {
        active = false;
    }

    ~ScopeGuard() noexcept {
        if (active) {
            try {
                cleanup();
            } catch (...) {
                terminate();
            }
        }
    }
};

// ============================================================
// 6. LOCK GUARD AND THREAD SAFETY
// ============================================================

class ConcurrentCounter {
private:
    mutable mutex mutexObject;
    unsigned long long value = 0;

public:
    void increment() {
        lock_guard<mutex> guard(mutexObject);
        ++value;
    }

    unsigned long long get() const {
        lock_guard<mutex> guard(mutexObject);
        return value;
    }
};

// ============================================================
// 7. NESTED RESOURCE MANAGEMENT
// ============================================================

class MultiResourceScope {
private:
    vector<unique_ptr<DatabaseConnection>> resources;

public:
    void add(const string& name) {
        auto resource = make_unique<DatabaseConnection>(name);

        // Ownership is recorded only after successful construction.
        resource->open();
        resources.push_back(move(resource));
    }

    void executeAll(const string& operation) {
        for (const auto& resource : resources) {
            resource->execute(operation);
        }
    }

    ~MultiResourceScope() noexcept {
        // unique_ptr destruction releases resources automatically.
        resources.clear();
    }
};

// ============================================================
// 8. TIME-BOUNDED EXECUTION SCOPE
// ============================================================

class TimedScope {
private:
    using Clock = chrono::steady_clock;
    Clock::time_point started;
    chrono::milliseconds maximumDuration;

public:
    explicit TimedScope(chrono::milliseconds maximum)
        : started(Clock::now()), maximumDuration(maximum) {
        if (maximum.count() <= 0) {
            throw invalid_argument("Duration must be positive");
        }
    }

    void check() const {
        auto elapsed = chrono::duration_cast<chrono::milliseconds>(
            Clock::now() - started
        );

        if (elapsed > maximumDuration) {
            throw ResourceError("Execution deadline exceeded");
        }
    }

    long long elapsedMilliseconds() const {
        return chrono::duration_cast<chrono::milliseconds>(
            Clock::now() - started
        ).count();
    }
};

// ============================================================
// 9. TEST FRAMEWORK
// ============================================================

void require(bool condition, const string& message) {
    if (!condition) {
        throw runtime_error("Assertion failed: " + message);
    }
}

void testConnectionCommit() {
    DatabaseConnection connection("development");

    {
        ConnectionScope scope(connection);
        scope.get().execute("SELECT 1");
        require(
            connection.getState() == ResourceState::OPEN,
            "Connection should be open"
        );
    }

    require(
        connection.getState() == ResourceState::CLOSED,
        "Connection should be closed"
    );
}

void testConnectionFailureCleanup() {
    DatabaseConnection connection("failure_test");

    try {
        ConnectionScope scope(connection);
        connection.execute("VALID QUERY");
        throw runtime_error("Simulated operation failure");
    } catch (const runtime_error&) {
        // Scope destruction has already closed the connection.
    }

    require(
        connection.getState() == ResourceState::CLOSED,
        "Failure cleanup did not execute"
    );
}

void testTransactionCommit() {
    AccountStore store;
    store.addAccount("A", 1000);
    store.addAccount("B", 500);

    {
        TransactionScope transaction(store);
        transaction.transfer("A", "B", 300);
        transaction.commit();
    }

    require(store.getBalance("A") == 700, "Incorrect source balance");
    require(store.getBalance("B") == 800, "Incorrect destination balance");
}

void testTransactionRollback() {
    AccountStore store;
    store.addAccount("A", 1000);
    store.addAccount("B", 500);

    try {
        TransactionScope transaction(store);
        transaction.transfer("A", "B", 300);
        throw TransactionError("Simulated failure");
    } catch (const TransactionError&) {
    }

    require(store.getBalance("A") == 1000, "Rollback failed");
    require(store.getBalance("B") == 500, "Rollback failed");
}

void testInsufficientFunds() {
    AccountStore store;
    store.addAccount("A", 100);
    store.addAccount("B", 500);

    bool rejected = false;

    try {
        TransactionScope transaction(store);
        transaction.transfer("A", "B", 200);
    } catch (const TransactionError&) {
        rejected = true;
    }

    require(rejected, "Insufficient funds were accepted");
    require(store.getBalance("A") == 100, "Invalid state after failure");
}

void testScopeGuard() {
    bool cleaned = false;

    {
        ScopeGuard guard([&cleaned]() {
            cleaned = true;
        });
    }

    require(cleaned, "Scope guard cleanup did not execute");

    cleaned = false;

    {
        ScopeGuard guard([&cleaned]() {
            cleaned = true;
        });

        guard.release();
    }

    require(!cleaned, "Released scope guard executed cleanup");
}

void testConcurrentCounter() {
    ConcurrentCounter counter;
    vector<thread> workers;

    for (int i = 0; i < 5; ++i) {
        workers.emplace_back([&counter]() {
            for (int j = 0; j < 10000; ++j) {
                counter.increment();
            }
        });
    }

    for (auto& worker : workers) {
        worker.join();
    }

    require(counter.get() == 50000, "Counter synchronization failed");
}

void testMultipleResources() {
    MultiResourceScope scope;

    scope.add("database");
    scope.add("cache");
    scope.add("storage");

    scope.executeAll("health_check");
}

void testTimedScope() {
    TimedScope scope(chrono::milliseconds(1000));
    scope.check();

    require(
        scope.elapsedMilliseconds() >= 0,
        "Invalid execution duration"
    );
}

// ============================================================
// 10. EXECUTION
// ============================================================

int main() {
    vector<pair<string, function<void()>>> tests = {
        {"Connection commit", testConnectionCommit},
        {"Connection failure cleanup", testConnectionFailureCleanup},
        {"Transaction commit", testTransactionCommit},
        {"Transaction rollback", testTransactionRollback},
        {"Insufficient funds", testInsufficientFunds},
        {"Scope guard", testScopeGuard},
        {"Concurrent counter", testConcurrentCounter},
        {"Multiple resources", testMultipleResources},
        {"Timed execution", testTimedScope}
    };

    size_t passed = 0;

    for (const auto& test : tests) {
        try {
            test.second();
            ++passed;
            cout << "[PASS] " << test.first << '\n';
        } catch (const exception& error) {
            cerr << "[FAIL] " << test.first
                 << ": " << error.what() << '\n';
            return 1;
        }
    }

    cout << "\nCompleted: " << passed
         << "/" << tests.size() << " tests passed\n";

    return 0;
}
