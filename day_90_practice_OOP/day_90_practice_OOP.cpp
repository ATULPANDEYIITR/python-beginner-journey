#include <algorithm>
#include <cassert>
#include <cmath>
#include <ctime>
#include <iomanip>
#include <iostream>
#include <map>
#include <memory>
#include <optional>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>
#include <utility>

using namespace std;

// ============================================================
// 1. ENUMS
// ============================================================

enum class BookCategory {
    Programming,
    Science,
    Business
};

enum class LoanStatus {
    Active,
    Returned,
    Overdue
};

// ============================================================
// 2. CUSTOM EXCEPTIONS
// ============================================================

class LibraryException : public runtime_error {
public:
    explicit LibraryException(const string& message)
        : runtime_error(message) {}
};

class ValidationException : public LibraryException {
public:
    using LibraryException::LibraryException;
};

class NotFoundException : public LibraryException {
public:
    using LibraryException::LibraryException;
};

class UnavailableException : public LibraryException {
public:
    using LibraryException::LibraryException;
};

// ============================================================
// 3. DATE UTILITIES
// ============================================================

class Date {
private:
    int year;
    int month;
    int day;

    static bool leapYear(int y) {
        return y % 400 == 0 || (y % 4 == 0 && y % 100 != 0);
    }

    static int daysInMonth(int y, int m) {
        static const int days[] = {
            31, 28, 31, 30, 31, 30,
            31, 31, 30, 31, 30, 31
        };

        if (m == 2 && leapYear(y)) return 29;
        return days[m - 1];
    }

    long long serial() const {
        tm value = {};
        value.tm_year = year - 1900;
        value.tm_mon = month - 1;
        value.tm_mday = day;
        value.tm_hour = 12;

        time_t timestamp = timegm(&value);

        if (timestamp == static_cast<time_t>(-1)) {
            throw ValidationException("Date conversion failed.");
        }

        return static_cast<long long>(timestamp / 86400);
    }

public:
    Date(int y, int m, int d)
        : year(y), month(m), day(d) {

        if (y < 1900 || y > 9999 ||
            m < 1 || m > 12 ||
            d < 1 || d > daysInMonth(y, m)) {
            throw ValidationException("Invalid calendar date.");
        }
    }

    Date addDays(int amount) const {
        tm value = {};
        value.tm_year = year - 1900;
        value.tm_mon = month - 1;
        value.tm_mday = day + amount;
        value.tm_hour = 12;

        if (timegm(&value) == static_cast<time_t>(-1)) {
            throw ValidationException("Date arithmetic failed.");
        }

        return Date(
            value.tm_year + 1900,
            value.tm_mon + 1,
            value.tm_mday
        );
    }

    int daysUntil(const Date& other) const {
        return static_cast<int>(other.serial() - serial());
    }

    bool operator<(const Date& other) const {
        return serial() < other.serial();
    }

    bool operator>(const Date& other) const {
        return serial() > other.serial();
    }

    string toString() const {
        ostringstream output;
        output << setfill('0')
               << setw(4) << year << "-"
               << setw(2) << month << "-"
               << setw(2) << day;

        return output.str();
    }
};

// ============================================================
// 4. ENCAPSULATION: BOOK
// ============================================================

class Book {
private:
    string id;
    string title;
    string author;
    BookCategory category;
    int totalCopies;
    int availableCopies;

public:
    Book(
        string bookId,
        string bookTitle,
        string bookAuthor,
        BookCategory bookCategory,
        int copies
    )
        : id(move(bookId)),
          title(move(bookTitle)),
          author(move(bookAuthor)),
          category(bookCategory),
          totalCopies(copies),
          availableCopies(copies) {

        if (id.empty() || title.empty() || author.empty()) {
            throw ValidationException("Book fields cannot be empty.");
        }

        if (copies < 0) {
            throw ValidationException("Invalid copy count.");
        }
    }

    const string& getId() const {
        return id;
    }

    const string& getTitle() const {
        return title;
    }

    int getAvailableCopies() const {
        return availableCopies;
    }

    void borrow() {
        if (availableCopies <= 0) {
            throw UnavailableException("No copies available.");
        }

        --availableCopies;
    }

    void returnCopy() {
        if (availableCopies >= totalCopies) {
            throw ValidationException("Invalid return operation.");
        }

        ++availableCopies;
    }

    void display() const {
        cout << id << " | " << title
             << " | Available: " << availableCopies
             << "/" << totalCopies << '\n';
    }
};

// ============================================================
// 5. ABSTRACTION: ABSTRACT MEMBER
// ============================================================

class Member {
private:
    string id;
    string name;
    string email;

public:
    Member(string memberId, string memberName, string memberEmail)
        : id(move(memberId)),
          name(move(memberName)),
          email(move(memberEmail)) {

        if (id.empty() || name.empty()) {
            throw ValidationException("Member identity is required.");
        }

        if (email.find('@') == string::npos) {
            throw ValidationException("Invalid email.");
        }
    }

    virtual ~Member() = default;

    const string& getId() const {
        return id;
    }

    const string& getName() const {
        return name;
    }

    const string& getEmail() const {
        return email;
    }

    virtual int borrowingLimit() const = 0;
    virtual int loanPeriod() const = 0;
    virtual double finePerDay() const = 0;

    double calculateFine(int overdueDays) const {
        return max(0, overdueDays) * finePerDay();
    }
};

// ============================================================
// 6. INHERITANCE: STUDENT AND FACULTY
// ============================================================

class Student : public Member {
public:
    using Member::Member;

    int borrowingLimit() const override {
        return 3;
    }

    int loanPeriod() const override {
        return 14;
    }

    double finePerDay() const override {
        return 1.0;
    }
};

class Faculty : public Member {
public:
    using Member::Member;

    int borrowingLimit() const override {
        return 10;
    }

    int loanPeriod() const override {
        return 30;
    }

    double finePerDay() const override {
        return 0.5;
    }
};

// ============================================================
// 7. COMPOSITION: LOAN
// ============================================================

class Loan {
private:
    string id;
    string bookId;
    string memberId;
    Date borrowedOn;
    Date dueOn;
    LoanStatus status;
    optional<Date> returnedOn;

public:
    Loan(
        string loanId,
        string book,
        string member,
        Date borrowed,
        Date due
    )
        : id(move(loanId)),
          bookId(move(book)),
          memberId(move(member)),
          borrowedOn(borrowed),
          dueOn(due),
          status(LoanStatus::Active) {

        if (due < borrowed) {
            throw ValidationException("Due date precedes borrowing date.");
        }
    }

    const string& getId() const {
        return id;
    }

    const string& getBookId() const {
        return bookId;
    }

    const string& getMemberId() const {
        return memberId;
    }

    LoanStatus getStatus() const {
        return status;
    }

    bool isOverdue(const Date& currentDate) const {
        return status == LoanStatus::Active && currentDate > dueOn;
    }

    int overdueDays(const Date& currentDate) const {
        const Date& effectiveDate =
            returnedOn.has_value() ? *returnedOn : currentDate;

        return max(0, dueOn.daysUntil(effectiveDate));
    }

    void markReturned(const Date& currentDate) {
        if (status != LoanStatus::Active) {
            throw ValidationException("Loan is not active.");
        }

        if (currentDate < borrowedOn) {
            throw ValidationException("Invalid return date.");
        }

        returnedOn = currentDate;
        status = LoanStatus::Returned;
    }
};

// ============================================================
// 8. POLYMORPHISM: NOTIFICATION INTERFACE
// ============================================================

class NotificationService {
public:
    virtual ~NotificationService() = default;

    virtual void send(
        const string& recipient,
        const string& message
    ) const = 0;
};

class ConsoleNotification : public NotificationService {
public:
    void send(
        const string& recipient,
        const string& message
    ) const override {

        cout << "[NOTIFICATION] "
             << recipient << ": "
             << message << '\n';
    }
};

class AuditNotification : public NotificationService {
public:
    void send(
        const string& recipient,
        const string& message
    ) const override {

        cerr << "[AUDIT] "
             << recipient << ": "
             << message << '\n';
    }
};

// ============================================================
// 9. REPOSITORY: OBJECT STORAGE
// ============================================================

class LibraryRepository {
private:
    map<string, unique_ptr<Book>> books;
    map<string, unique_ptr<Member>> members;
    map<string, Loan> loans;

public:
    void addBook(unique_ptr<Book> book) {
        const string id = book->getId();

        if (books.count(id)) {
            throw ValidationException("Duplicate book ID.");
        }

        books.emplace(id, move(book));
    }

    void addMember(unique_ptr<Member> member) {
        const string id = member->getId();

        if (members.count(id)) {
            throw ValidationException("Duplicate member ID.");
        }

        members.emplace(id, move(member));
    }

    Book& getBook(const string& id) {
        auto it = books.find(id);

        if (it == books.end()) {
            throw NotFoundException("Book not found.");
        }

        return *it->second;
    }

    Member& getMember(const string& id) {
        auto it = members.find(id);

        if (it == members.end()) {
            throw NotFoundException("Member not found.");
        }

        return *it->second;
    }

    Loan& getLoan(const string& id) {
        auto it = loans.find(id);

        if (it == loans.end()) {
            throw NotFoundException("Loan not found.");
        }

        return it->second;
    }

    void addLoan(const Loan& loan) {
        if (loans.count(loan.getId())) {
            throw ValidationException("Duplicate loan ID.");
        }

        loans.emplace(loan.getId(), loan);
    }

    int activeLoanCount(const string& memberId) const {
        int count = 0;

        for (const auto& entry : loans) {
            if (entry.second.getMemberId() == memberId &&
                entry.second.getStatus() == LoanStatus::Active) {
                ++count;
            }
        }

        return count;
    }

    vector<Loan*> overdueLoans(const Date& currentDate) {
        vector<Loan*> result;

        for (auto& entry : loans) {
            if (entry.second.isOverdue(currentDate)) {
                result.push_back(&entry.second);
            }
        }

        return result;
    }

    size_t bookCount() const {
        return books.size();
    }

    size_t memberCount() const {
        return members.size();
    }

    size_t loanCount() const {
        return loans.size();
    }

    size_t activeLoanCount() const {
        size_t count = 0;

        for (const auto& entry : loans) {
            if (entry.second.getStatus() == LoanStatus::Active) {
                ++count;
            }
        }

        return count;
    }
};

// ============================================================
// 10. SERVICE: DOMAIN WORKFLOW
// ============================================================

class LibraryService {
private:
    LibraryRepository& repository;
    const NotificationService& notification;
    int sequence = 0;

public:
    LibraryService(
        LibraryRepository& repo,
        const NotificationService& notifier
    )
        : repository(repo), notification(notifier) {}

    string borrowBook(
        const string& memberId,
        const string& bookId,
        const Date& currentDate
    ) {
        Member& member = repository.getMember(memberId);
        Book& book = repository.getBook(bookId);

        if (repository.activeLoanCount(memberId) >=
            member.borrowingLimit()) {
            throw ValidationException("Borrowing limit exceeded.");
        }

        if (book.getAvailableCopies() <= 0) {
            throw UnavailableException("Book unavailable.");
        }

        string loanId = "L" + to_string(++sequence);

        Loan loan(
            loanId,
            bookId,
            memberId,
            currentDate,
            currentDate.addDays(member.loanPeriod())
        );

        // Apply changes only after domain validation succeeds.
        book.borrow();

        try {
            repository.addLoan(loan);
        } catch (...) {
            book.returnCopy();
            throw;
        }

        notification.send(
            member.getEmail(),
            "Borrowed " + book.getTitle()
        );

        return loanId;
    }

    double returnBook(
        const string& loanId,
        const Date& currentDate
    ) {
        Loan& loan = repository.getLoan(loanId);

        if (loan.getStatus() != LoanStatus::Active) {
            throw ValidationException("Loan already returned.");
        }

        Member& member = repository.getMember(loan.getMemberId());
        Book& book = repository.getBook(loan.getBookId());

        const int overdue = loan.overdueDays(currentDate);
        const double fine = member.calculateFine(overdue);

        // Restore inventory and then complete the loan transition.
        book.returnCopy();

        try {
            loan.markReturned(currentDate);
        } catch (...) {
            book.borrow();
            throw;
        }

        notification.send(
            member.getEmail(),
            "Returned " + book.getTitle()
        );

        return fine;
    }

    void showOverdue(const Date& currentDate) {
        auto overdue = repository.overdueLoans(currentDate);

        cout << "\nOverdue loan count: "
             << overdue.size() << '\n';

        for (const Loan* loan : overdue) {
            cout << "Loan ID: " << loan->getId() << '\n';
        }
    }

    void showReport() const {
        cout << "\n--- LIBRARY REPORT ---\n";
        cout << "Books: " << repository.bookCount() << '\n';
        cout << "Members: " << repository.memberCount() << '\n';
        cout << "Loans: " << repository.loanCount() << '\n';
        cout << "Active loans: "
             << repository.activeLoanCount() << '\n';
    }
};

// ============================================================
// 11. MAIN APPLICATION
// ============================================================

int main() {
    try {
        LibraryRepository repository;

        repository.addBook(make_unique<Book>(
            "B001",
            "C++ Programming",
            "Bjarne Stroustrup",
            BookCategory::Programming,
            4
        ));

        repository.addBook(make_unique<Book>(
            "B002",
            "Quantum Mechanics",
            "David Griffiths",
            BookCategory::Science,
            2
        ));

        repository.addMember(make_unique<Student>(
            "M001",
            "Aarav",
            "aarav@example.com"
        ));

        repository.addMember(make_unique<Faculty>(
            "M002",
            "Dr. Sharma",
            "sharma@example.com"
        ));

        ConsoleNotification notifier;

        LibraryService library(repository, notifier);

        Date today(2026, 11, 30);

        cout << "--- OBJECT-ORIENTED LIBRARY SYSTEM ---\n";

        Book& book = repository.getBook("B001");
        book.display();

        Member& student = repository.getMember("M001");
        Member& faculty = repository.getMember("M002");

        cout << "\nStudent borrowing limit: "
             << student.borrowingLimit() << '\n';

        cout << "Faculty borrowing limit: "
             << faculty.borrowingLimit() << '\n';

        cout << "Student fine for 5 days: "
             << student.calculateFine(5) << '\n';

        cout << "Faculty fine for 5 days: "
             << faculty.calculateFine(5) << '\n';

        string loanId = library.borrowBook(
            "M001",
            "B001",
            today
        );

        cout << "\nCreated loan: " << loanId << '\n';

        Date overdueDate = today.addDays(19);

        library.showOverdue(overdueDate);

        double fine = library.returnBook(
            loanId,
            overdueDate
        );

        cout << "Return fine: " << fine << '\n';

        library.showReport();

        assert(fabs(fine - 5.0) < 0.001);
        assert(repository.getBook("B001").getAvailableCopies() == 4);
        assert(repository.activeLoanCount() == 0);

        // Test invalid operations.
        try {
            library.returnBook(loanId, overdueDate);
        } catch (const LibraryException& error) {
            cout << "\nExpected failure: "
                 << error.what() << '\n';
        }

        try {
            repository.getBook("UNKNOWN");
        } catch (const LibraryException& error) {
            cout << "Lookup failure: "
                 << error.what() << '\n';
        }

        // Test invalid dates.
        try {
            Date invalid(2026, 2, 30);
        } catch (const LibraryException& error) {
            cout << "Date validation: "
                 << error.what() << '\n';
        }

        cout << "\nAll checks completed successfully.\n";

    } catch (const exception& error) {
        cerr << "Application failure: "
             << error.what() << '\n';

        return 1;
    }

    return 0;
}
