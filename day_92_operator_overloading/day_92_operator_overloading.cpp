#include <algorithm>
#include <cmath>
#include <iomanip>
#include <iostream>
#include <numeric>
#include <stdexcept>
#include <string>
#include <unordered_map>
#include <vector>
#include <utility>

using namespace std;

class OperatorException : public runtime_error {
public:
    explicit OperatorException(const string& message)
        : runtime_error(message) {}
};

class Money {
private:
    long long minorUnits;
    string currency;

    void validateCurrency() const {
        if (currency.size() != 3 ||
            !all_of(currency.begin(), currency.end(),
                [](unsigned char c) {
                    return c >= 'A' && c <= 'Z';
                })) {
            throw OperatorException("Invalid currency code.");
        }
    }

    void checkCurrency(const Money& other) const {
        if (currency != other.currency) {
            throw OperatorException("Currency mismatch.");
        }
    }

public:
    Money(long long minorUnits, string currency = "INR")
        : minorUnits(minorUnits), currency(move(currency)) {
        validateCurrency();
    }

    long long getMinorUnits() const {
        return minorUnits;
    }

    const string& getCurrency() const {
        return currency;
    }

    Money operator+(const Money& other) const {
        checkCurrency(other);

        if ((other.minorUnits > 0 &&
             minorUnits > numeric_limits<long long>::max() - other.minorUnits) ||
            (other.minorUnits < 0 &&
             minorUnits < numeric_limits<long long>::min() - other.minorUnits)) {
            throw overflow_error("Monetary addition overflow.");
        }

        return Money(minorUnits + other.minorUnits, currency);
    }

    Money operator-(const Money& other) const {
        checkCurrency(other);

        if (other.minorUnits == numeric_limits<long long>::min()) {
            throw overflow_error("Monetary subtraction overflow.");
        }

        return *this + Money(-other.minorUnits, currency);
    }

    Money operator*(long long factor) const {
        if (factor != 0 &&
            (minorUnits > numeric_limits<long long>::max() / factor ||
             minorUnits < numeric_limits<long long>::min() / factor)) {
            throw overflow_error("Monetary multiplication overflow.");
        }

        return Money(minorUnits * factor, currency);
    }

    Money operator/(long long divisor) const {
        if (divisor == 0) {
            throw domain_error("Division by zero.");
        }

        if (minorUnits == numeric_limits<long long>::min() &&
            divisor == -1) {
            throw overflow_error("Monetary division overflow.");
        }

        return Money(minorUnits / divisor, currency);
    }

    bool operator==(const Money& other) const {
        return currency == other.currency &&
               minorUnits == other.minorUnits;
    }

    bool operator<(const Money& other) const {
        checkCurrency(other);
        return minorUnits < other.minorUnits;
    }

    friend ostream& operator<<(ostream& output, const Money& money) {
        long long absoluteValue = money.minorUnits;
        bool negative = absoluteValue < 0;

        unsigned long long magnitude = negative
            ? static_cast<unsigned long long>(-(absoluteValue + 1)) + 1
            : static_cast<unsigned long long>(absoluteValue);

        if (negative) output << "-";

        output << money.currency << " "
               << magnitude / 100 << "."
               << setw(2) << setfill('0')
               << magnitude % 100
               << setfill(' ');

        return output;
    }
};

class Vector {
private:
    vector<double> values;

    void validate() const {
        if (values.empty()) {
            throw OperatorException("Vector cannot be empty.");
        }

        for (double value : values) {
            if (!isfinite(value)) {
                throw OperatorException("Non-finite vector element.");
            }
        }
    }

    void checkDimension(const Vector& other) const {
        if (values.size() != other.values.size()) {
            throw OperatorException("Vector dimensions do not match.");
        }
    }

public:
    explicit Vector(vector<double> values)
        : values(move(values)) {
        validate();
    }

    Vector operator+(const Vector& other) const {
        checkDimension(other);

        vector<double> result(values.size());

        transform(values.begin(), values.end(),
                   other.values.begin(), result.begin(),
                   plus<double>());

        return Vector(move(result));
    }

    Vector operator-(const Vector& other) const {
        checkDimension(other);

        vector<double> result(values.size());

        transform(values.begin(), values.end(),
                   other.values.begin(), result.begin(),
                   minus<double>());

        return Vector(move(result));
    }

    Vector operator*(double scalar) const {
        if (!isfinite(scalar)) {
            throw OperatorException("Scalar must be finite.");
        }

        vector<double> result = values;

        for (double& value : result) {
            value *= scalar;
        }

        return Vector(move(result));
    }

    double operator*(const Vector& other) const {
        checkDimension(other);

        return inner_product(
            values.begin(),
            values.end(),
            other.values.begin(),
            0.0
        );
    }

    Vector operator/(double divisor) const {
        if (!isfinite(divisor) || divisor == 0) {
            throw domain_error("Invalid vector divisor.");
        }

        return *this * (1.0 / divisor);
    }

    double magnitude() const {
        return sqrt(inner_product(
            values.begin(), values.end(),
            values.begin(), 0.0
        ));
    }

    friend ostream& operator<<(ostream& output, const Vector& vector) {
        output << "(";

        for (size_t i = 0; i < vector.values.size(); ++i) {
            if (i > 0) output << ", ";
            output << vector.values[i];
        }

        output << ")";
        return output;
    }
};

enum class CheckStatus {
    PASSED,
    FAILED,
    PENDING
};

struct RepositoryPolicy {
    int requiredApprovals;
    bool requireTests;
    bool requireLinearHistory;
};

class MergeRequest {
private:
    string identifier;
    int approvals = 0;
    bool draft = true;
    bool conflicts = false;
    bool conversationsResolved = false;
    bool linearHistory = true;
    unordered_map<string, CheckStatus> checks;

public:
    explicit MergeRequest(string identifier)
        : identifier(move(identifier)) {
        if (this->identifier.empty()) {
            throw OperatorException("Request identifier is required.");
        }
    }

    void markReady() {
        draft = false;
    }

    void setConflicts(bool value) {
        conflicts = value;
    }

    void setConversationsResolved(bool value) {
        conversationsResolved = value;
    }

    void setLinearHistory(bool value) {
        linearHistory = value;
    }

    void addApproval() {
        ++approvals;
    }

    void setCheck(const string& name, CheckStatus status) {
        if (name.empty()) {
            throw OperatorException("Check name is required.");
        }

        checks[name] = status;
    }

    bool eligible(const RepositoryPolicy& policy) const {
        if (draft || conflicts || !conversationsResolved) {
            return false;
        }

        if (approvals < policy.requiredApprovals) {
            return false;
        }

        if (policy.requireLinearHistory && !linearHistory) {
            return false;
        }

        if (policy.requireTests) {
            auto iterator = checks.find("tests");

            if (iterator == checks.end() ||
                iterator->second != CheckStatus::PASSED) {
                return false;
            }
        }

        return all_of(checks.begin(), checks.end(),
            [](const auto& check) {
                return check.second != CheckStatus::FAILED &&
                       check.second != CheckStatus::PENDING;
            });
    }

    const string& getIdentifier() const {
        return identifier;
    }
};

void demonstrateArithmetic() {
    cout << "=== Money Operators ===\n";

    Money salary(7500000);
    Money allowance(1250000);
    Money deduction(500000);

    Money gross = salary + allowance;
    Money net = gross - deduction;

    cout << "Salary: " << salary << '\n';
    cout << "Gross: " << gross << '\n';
    cout << "Net: " << net << '\n';
    cout << "Double net: " << net * 2 << '\n';
    cout << "Half net: " << net / 2 << '\n';
    cout << "Net exceeds salary: " << boolalpha
         << (net > salary) << '\n';

    cout << "\n=== Vector Operators ===\n";

    Vector first({3, 4, 5});
    Vector second({1, 2, 3});

    cout << "Addition: " << first + second << '\n';
    cout << "Subtraction: " << first - second << '\n';
    cout << "Scaling: " << first * 2 << '\n';
    cout << "Division: " << first / 2 << '\n';
    cout << "Dot product: " << first * second << '\n';
    cout << "Magnitude: " << first.magnitude() << '\n';
}

void demonstrateGovernance() {
    cout << "\n=== Repository Merge Governance ===\n";

    RepositoryPolicy policy{
        2,
        true,
        true
    };

    MergeRequest request("PR-104");

    request.markReady();
    request.addApproval();
    request.addApproval();

    request.setConversationsResolved(true);
    request.setLinearHistory(true);
    request.setCheck("tests", CheckStatus::PASSED);
    request.setCheck("security", CheckStatus::PASSED);

    cout << "Request: " << request.getIdentifier() << '\n';
    cout << "Merge eligible: "
         << boolalpha << request.eligible(policy) << '\n';

    request.setCheck("security", CheckStatus::FAILED);

    cout << "After failed security check: "
         << request.eligible(policy) << '\n';
}

int main() {
    try {
        demonstrateArithmetic();
        demonstrateGovernance();

        cout << "\n=== Failure Handling ===\n";

        try {
            Money inr(10000, "INR");
            Money usd(10000, "USD");
            cout << inr + usd << '\n';
        } catch (const exception& error) {
            cout << "Expected error: " << error.what() << '\n';
        }

        try {
            Vector first({1, 2});
            Vector second({1, 2, 3});
            cout << first + second << '\n';
        } catch (const exception& error) {
            cout << "Expected error: " << error.what() << '\n';
        }

    } catch (const exception& error) {
        cerr << "Application error: " << error.what() << '\n';
        return 1;
    }

    return 0;
}
