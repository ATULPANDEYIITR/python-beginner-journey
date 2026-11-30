"use strict";

const { EventEmitter } = require("node:events");
const fs = require("node:fs/promises");

// ============================================================
// 1. ENUM-LIKE CONSTANTS
// ============================================================

const MemberType = Object.freeze({
    STUDENT: "STUDENT",
    FACULTY: "FACULTY"
});

const LoanStatus = Object.freeze({
    ACTIVE: "ACTIVE",
    RETURNED: "RETURNED",
    OVERDUE: "OVERDUE"
});

const BookCategory = Object.freeze({
    PROGRAMMING: "PROGRAMMING",
    SCIENCE: "SCIENCE",
    BUSINESS: "BUSINESS"
});

// ============================================================
// 2. CUSTOM ERRORS
// ============================================================

class LibraryError extends Error {
    constructor(message) {
        super(message);
        this.name = new.target.name;
    }
}

class ValidationError extends LibraryError {}
class NotFoundError extends LibraryError {}
class BookUnavailableError extends LibraryError {}

// ============================================================
// 3. VALIDATION UTILITIES
// ============================================================

function requireString(value, field) {
    if (typeof value !== "string" || !value.trim()) {
        throw new ValidationError(`${field} is required.`);
    }

    return value.trim();
}

function requireInteger(value, field, minimum = 0) {
    if (!Number.isSafeInteger(value) || value < minimum) {
        throw new ValidationError(
            `${field} must be an integer >= ${minimum}.`
        );
    }

    return value;
}

function parseDate(value) {
    if (!(value instanceof Date) || Number.isNaN(value.getTime())) {
        throw new ValidationError("Invalid date.");
    }

    return new Date(value.getTime());
}

function addDays(date, days) {
    const result = new Date(date.getTime());
    result.setUTCDate(result.getUTCDate() + days);
    return result;
}

function daysBetween(later, earlier) {
    return Math.max(
        0,
        Math.floor(
            (Date.UTC(
                later.getUTCFullYear(),
                later.getUTCMonth(),
                later.getUTCDate()
            ) - Date.UTC(
                earlier.getUTCFullYear(),
                earlier.getUTCMonth(),
                earlier.getUTCDate()
            )) / 86400000
        )
    );
}

// ============================================================
// 4. ENCAPSULATION: Book
// ============================================================

class Book {
    #availableCopies;
    #totalCopies;

    constructor({ id, title, author, category, copies }) {
        this.id = requireString(id, "Book ID");
        this.title = requireString(title, "Title");
        this.author = requireString(author, "Author");

        if (!Object.values(BookCategory).includes(category)) {
            throw new ValidationError("Invalid book category.");
        }

        this.category = category;
        this.#totalCopies = requireInteger(copies, "Copies");
        this.#availableCopies = copies;
    }

    get availableCopies() {
        return this.#availableCopies;
    }

    get totalCopies() {
        return this.#totalCopies;
    }

    borrow() {
        if (this.#availableCopies === 0) {
            throw new BookUnavailableError(
                `${this.title} is unavailable.`
            );
        }

        this.#availableCopies--;
    }

    returnCopy() {
        if (this.#availableCopies >= this.#totalCopies) {
            throw new ValidationError("Invalid book return.");
        }

        this.#availableCopies++;
    }

    toJSON() {
        return {
            id: this.id,
            title: this.title,
            author: this.author,
            category: this.category,
            availableCopies: this.#availableCopies,
            totalCopies: this.#totalCopies
        };
    }
}

// ============================================================
// 5. ABSTRACTION AND INHERITANCE: Members
// ============================================================

class Member {
    constructor({ id, name, email }) {
        this.id = requireString(id, "Member ID");
        this.name = requireString(name, "Member name");
        this.email = requireString(email, "Email");

        if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(this.email)) {
            throw new ValidationError("Invalid email.");
        }
    }

    get borrowingLimit() {
        throw new Error("Abstract method: borrowingLimit");
    }

    get loanPeriod() {
        throw new Error("Abstract method: loanPeriod");
    }

    calculateFine(overdueDays) {
        requireInteger(overdueDays, "Overdue days");

        return overdueDays * 2;
    }
}

class Student extends Member {
    get borrowingLimit() {
        return 3;
    }

    get loanPeriod() {
        return 14;
    }

    calculateFine(overdueDays) {
        requireInteger(overdueDays, "Overdue days");
        return overdueDays * 1;
    }
}

class Faculty extends Member {
    get borrowingLimit() {
        return 10;
    }

    get loanPeriod() {
        return 30;
    }

    calculateFine(overdueDays) {
        requireInteger(overdueDays, "Overdue days");
        return overdueDays * 0.5;
    }
}

// ============================================================
// 6. COMPOSITION: Loan
// ============================================================

class Loan {
    constructor({ id, bookId, memberId, borrowedOn, dueOn }) {
        this.id = requireString(id, "Loan ID");
        this.bookId = requireString(bookId, "Book ID");
        this.memberId = requireString(memberId, "Member ID");
        this.borrowedOn = parseDate(borrowedOn);
        this.dueOn = parseDate(dueOn);
        this.status = LoanStatus.ACTIVE;
        this.returnedOn = null;
    }

    isOverdue(currentDate) {
        return (
            this.status === LoanStatus.ACTIVE &&
            parseDate(currentDate) > this.dueOn
        );
    }

    overdueDays(currentDate) {
        const effectiveDate = this.returnedOn || parseDate(currentDate);

        return daysBetween(effectiveDate, this.dueOn);
    }
}

// ============================================================
// 7. POLYMORPHISM: Notification strategies
// ============================================================

class NotificationStrategy {
    send(recipient, message) {
        throw new Error("Notification strategy not implemented.");
    }
}

class ConsoleNotifier extends NotificationStrategy {
    send(recipient, message) {
        console.log(`[NOTIFICATION] ${recipient}: ${message}`);
    }
}

class AuditNotifier extends NotificationStrategy {
    send(recipient, message) {
        console.log(
            JSON.stringify({
                event: "NOTIFICATION",
                recipient,
                message,
                timestamp: new Date().toISOString()
            })
        );
    }
}

// ============================================================
// 8. EVENT-DRIVEN ARCHITECTURE
// ============================================================

class LibraryEventBus extends EventEmitter {
    publish(eventName, payload) {
        this.emit(eventName, Object.freeze({ ...payload }));
    }
}

// ============================================================
// 9. REPOSITORY PATTERN
// ============================================================

class LibraryRepository {
    #books = new Map();
    #members = new Map();
    #loans = new Map();

    addBook(book) {
        if (this.#books.has(book.id)) {
            throw new ValidationError("Duplicate book ID.");
        }

        this.#books.set(book.id, book);
    }

    addMember(member) {
        if (this.#members.has(member.id)) {
            throw new ValidationError("Duplicate member ID.");
        }

        this.#members.set(member.id, member);
    }

    getBook(id) {
        const book = this.#books.get(id);

        if (!book) throw new NotFoundError("Book not found.");

        return book;
    }

    getMember(id) {
        const member = this.#members.get(id);

        if (!member) throw new NotFoundError("Member not found.");

        return member;
    }

    getLoan(id) {
        const loan = this.#loans.get(id);

        if (!loan) throw new NotFoundError("Loan not found.");

        return loan;
    }

    addLoan(loan) {
        if (this.#loans.has(loan.id)) {
            throw new ValidationError("Duplicate loan ID.");
        }

        this.#loans.set(loan.id, loan);
    }

    getActiveLoans(memberId) {
        return [...this.#loans.values()].filter(
            loan =>
                loan.memberId === memberId &&
                loan.status === LoanStatus.ACTIVE
        );
    }

    getAllLoans() {
        return [...this.#loans.values()];
    }

    getAllBooks() {
        return [...this.#books.values()];
    }

    getAllMembers() {
        return [...this.#members.values()];
    }

    findBooks(keyword) {
        const normalized = keyword.trim().toLowerCase();

        if (!normalized) return [];

        return this.getAllBooks().filter(
            book =>
                book.title.toLowerCase().includes(normalized) ||
                book.author.toLowerCase().includes(normalized)
        );
    }
}

// ============================================================
// 10. APPLICATION SERVICE
// ============================================================

class LibraryService {
    #repository;
    #notifier;
    #eventBus;
    #sequence = 0;

    constructor(repository, notifier, eventBus) {
        this.#repository = repository;
        this.#notifier = notifier;
        this.#eventBus = eventBus;
    }

    async borrowBook(memberId, bookId, currentDate) {
        const member = this.#repository.getMember(memberId);
        const book = this.#repository.getBook(bookId);
        const date = parseDate(currentDate);

        const activeLoans =
            this.#repository.getActiveLoans(memberId);

        if (activeLoans.length >= member.borrowingLimit) {
            throw new ValidationError("Borrowing limit exceeded.");
        }

        if (book.availableCopies === 0) {
            throw new BookUnavailableError("No copies available.");
        }

        // Validate all business rules before mutating domain state.
        const loan = new Loan({
            id: `L${String(++this.#sequence).padStart(4, "0")}`,
            bookId,
            memberId,
            borrowedOn: date,
            dueOn: addDays(date, member.loanPeriod)
        });

        book.borrow();
        this.#repository.addLoan(loan);

        this.#eventBus.publish("book.borrowed", {
            loanId: loan.id,
            bookId,
            memberId,
            dueOn: loan.dueOn.toISOString()
        });

        await this.#notifier.send(
            member.email,
            `Borrowed ${book.title}. Due ${loan.dueOn.toISOString()}`
        );

        return loan;
    }

    async returnBook(loanId, currentDate) {
        const loan = this.#repository.getLoan(loanId);

        if (loan.status !== LoanStatus.ACTIVE) {
            throw new ValidationError("Loan is not active.");
        }

        const member = this.#repository.getMember(loan.memberId);
        const book = this.#repository.getBook(loan.bookId);
        const date = parseDate(currentDate);

        if (date < loan.borrowedOn) {
            throw new ValidationError(
                "Return date cannot precede borrowing date."
            );
        }

        const fine = member.calculateFine(
            loan.overdueDays(date)
        );

        book.returnCopy();
        loan.status = LoanStatus.RETURNED;
        loan.returnedOn = date;

        this.#eventBus.publish("book.returned", {
            loanId,
            fine,
            returnedOn: date.toISOString()
        });

        await this.#notifier.send(
            member.email,
            `Returned ${book.title}. Fine: ${fine}`
        );

        return fine;
    }

    getOverdueLoans(currentDate) {
        const date = parseDate(currentDate);

        return this.#repository.getAllLoans().filter(
            loan => loan.isOverdue(date)
        );
    }

    generateReport() {
        const loans = this.#repository.getAllLoans();

        return {
            books: this.#repository.getAllBooks().length,
            members: this.#repository.getAllMembers().length,
            loans: loans.length,
            active: loans.filter(
                loan => loan.status === LoanStatus.ACTIVE
            ).length,
            returned: loans.filter(
                loan => loan.status === LoanStatus.RETURNED
            ).length
        };
    }
}

// ============================================================
// 11. ASYNCHRONOUS FILE SERVICE
// ============================================================

class ReportService {
    static async export(report, filename) {
        if (!filename.endsWith(".json")) {
            throw new ValidationError("JSON extension required.");
        }

        await fs.writeFile(
            filename,
            JSON.stringify(report, null, 2),
            {
                encoding: "utf8",
                flag: "w",
                mode: 0o600
            }
        );
    }
}

// ============================================================
// 12. APPLICATION EXECUTION
// ============================================================

async function main() {
    const repository = new LibraryRepository();
    const eventBus = new LibraryEventBus();
    const notifier = new ConsoleNotifier();

    eventBus.on("book.borrowed", event => {
        console.log("EVENT: Book borrowed", event);
    });

    eventBus.on("book.returned", event => {
        console.log("EVENT: Book returned", event);
    });

    repository.addBook(
        new Book({
            id: "B001",
            title: "JavaScript: The Definitive Guide",
            author: "David Flanagan",
            category: BookCategory.PROGRAMMING,
            copies: 4
        })
    );

    repository.addBook(
        new Book({
            id: "B002",
            title: "Quantum Physics",
            author: "David Griffiths",
            category: BookCategory.SCIENCE,
            copies: 2
        })
    );

    repository.addMember(
        new Student({
            id: "M001",
            name: "Aarav",
            email: "aarav@example.com"
        })
    );

    repository.addMember(
        new Faculty({
            id: "M002",
            name: "Dr. Sharma",
            email: "sharma@example.com"
        })
    );

    const library = new LibraryService(
        repository,
        notifier,
        eventBus
    );

    const today = new Date("2026-11-30T00:00:00Z");

    console.log("\n--- OBJECT-ORIENTED LIBRARY ---");

    const student = repository.getMember("M001");
    const faculty = repository.getMember("M002");

    console.log("Student limit:", student.borrowingLimit);
    console.log("Faculty limit:", faculty.borrowingLimit);

    console.log(
        "Student fine for 5 days:",
        student.calculateFine(5)
    );

    const loan = await library.borrowBook(
        "M001",
        "B001",
        today
    );

    console.log("Loan created:", loan.id);

    const overdueDate = addDays(loan.dueOn, 5);

    console.log(
        "Overdue loans:",
        library.getOverdueLoans(overdueDate).length
    );

    const fine = await library.returnBook(
        loan.id,
        overdueDate
    );

    console.log("Fine:", fine);

    console.log(
        "Search:",
        repository.findBooks("javascript").map(book => book.title)
    );

    console.log("\nReport:", library.generateReport());

    await ReportService.export(
        library.generateReport(),
        "library_report_js.json"
    );

    console.log("Report exported.");

    // Verify domain behavior.
    console.assert(fine === 5);
    console.assert(student.borrowingLimit === 3);
    console.assert(faculty.borrowingLimit === 10);
    console.assert(loan.status === LoanStatus.RETURNED);

    // Verify failure handling.
    try {
        await library.borrowBook(
            "UNKNOWN",
            "B001",
            today
        );
    } catch (error) {
        console.log("Expected error:", error.message);
    }

    try {
        await library.returnBook(loan.id, overdueDate);
    } catch (error) {
        console.log("Duplicate return rejected:", error.message);
    }

    console.log("Application completed.");
}

main().catch(error => {
    console.error("Application failure:", error.message);
    process.exitCode = 1;
});
