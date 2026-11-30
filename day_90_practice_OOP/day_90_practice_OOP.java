import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.UUID;

// ============================================================
// 1. ENUMS
// ============================================================

enum BookCategory {
    PROGRAMMING,
    SCIENCE,
    BUSINESS
}

enum LoanStatus {
    ACTIVE,
    RETURNED
}

// ============================================================
// 2. CUSTOM EXCEPTIONS
// ============================================================

class LibraryException extends RuntimeException {
    public LibraryException(String message) {
        super(message);
    }
}

class ValidationException extends LibraryException {
    public ValidationException(String message) {
        super(message);
    }
}

class ResourceNotFoundException extends LibraryException {
    public ResourceNotFoundException(String message) {
        super(message);
    }
}

class BookUnavailableException extends LibraryException {
    public BookUnavailableException(String message) {
        super(message);
    }
}

// ============================================================
// 3. VALIDATION UTILITY
// ============================================================

final class Validation {
    private Validation() {}

    static String required(String value, String field) {
        if (value == null || value.isBlank()) {
            throw new ValidationException(
                field + " is required."
            );
        }

        return value.trim();
    }

    static String email(String value) {
        String result = required(value, "Email");

        if (!result.matches("^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$")) {
            throw new ValidationException("Invalid email address.");
        }

        return result;
    }

    static int nonNegative(int value, String field) {
        if (value < 0) {
            throw new ValidationException(
                field + " cannot be negative."
            );
        }

        return value;
    }
}

// ============================================================
// 4. IMMUTABLE BOOK IDENTITY AND ENCAPSULATED INVENTORY
// ============================================================

final class Book {
    private final String id;
    private final String title;
    private final String author;
    private final BookCategory category;

    private final int totalCopies;
    private int availableCopies;

    public Book(
        String id,
        String title,
        String author,
        BookCategory category,
        int copies
    ) {
        this.id = Validation.required(id, "Book ID");
        this.title = Validation.required(title, "Title");
        this.author = Validation.required(author, "Author");
        this.category = Objects.requireNonNull(category);

        this.totalCopies = Validation.nonNegative(
            copies,
            "Copies"
        );

        this.availableCopies = copies;
    }

    public String getId() {
        return id;
    }

    public String getTitle() {
        return title;
    }

    public String getAuthor() {
        return author;
    }

    public BookCategory getCategory() {
        return category;
    }

    public synchronized int getAvailableCopies() {
        return availableCopies;
    }

    public synchronized void borrow() {
        if (availableCopies <= 0) {
            throw new BookUnavailableException(
                "No available copies of " + title
            );
        }

        availableCopies--;
    }

    public synchronized void returnCopy() {
        if (availableCopies >= totalCopies) {
            throw new ValidationException(
                "Invalid book return."
            );
        }

        availableCopies++;
    }

    @Override
    public String toString() {
        return id + " | " + title
            + " | Available: " + getAvailableCopies()
            + "/" + totalCopies;
    }
}

// ============================================================
// 5. ABSTRACTION: MEMBER CONTRACT
// ============================================================

abstract class Member {
    private final String id;
    private final String name;
    private final String email;

    protected Member(
        String id,
        String name,
        String email
    ) {
        this.id = Validation.required(id, "Member ID");
        this.name = Validation.required(name, "Name");
        this.email = Validation.email(email);
    }

    public final String getId() {
        return id;
    }

    public final String getName() {
        return name;
    }

    public final String getEmail() {
        return email;
    }

    public abstract int borrowingLimit();

    public abstract int loanPeriod();

    public abstract double finePerDay();

    public final double calculateFine(int overdueDays) {
        Validation.nonNegative(overdueDays, "Overdue days");

        return Math.round(
            overdueDays * finePerDay() * 100.0
        ) / 100.0;
    }
}

// ============================================================
// 6. INHERITANCE: STUDENT AND FACULTY
// ============================================================

final class Student extends Member {
    public Student(String id, String name, String email) {
        super(id, name, email);
    }

    @Override
    public int borrowingLimit() {
        return 3;
    }

    @Override
    public int loanPeriod() {
        return 14;
    }

    @Override
    public double finePerDay() {
        return 1.0;
    }
}

final class Faculty extends Member {
    public Faculty(String id, String name, String email) {
        super(id, name, email);
    }

    @Override
    public int borrowingLimit() {
        return 10;
    }

    @Override
    public int loanPeriod() {
        return 30;
    }

    @Override
    public double finePerDay() {
        return 0.5;
    }
}

// ============================================================
// 7. COMPOSITION: LOAN RECORD
// ============================================================

final class Loan {
    private final String id;
    private final String bookId;
    private final String memberId;
    private final LocalDate borrowedOn;
    private final LocalDate dueOn;

    private LoanStatus status;
    private LocalDate returnedOn;

    public Loan(
        String id,
        String bookId,
        String memberId,
        LocalDate borrowedOn,
        LocalDate dueOn
    ) {
        this.id = Validation.required(id, "Loan ID");
        this.bookId = Validation.required(bookId, "Book ID");
        this.memberId = Validation.required(memberId, "Member ID");

        this.borrowedOn = Objects.requireNonNull(borrowedOn);
        this.dueOn = Objects.requireNonNull(dueOn);

        if (dueOn.isBefore(borrowedOn)) {
            throw new ValidationException(
                "Due date cannot precede borrowing date."
            );
        }

        this.status = LoanStatus.ACTIVE;
    }

    public String getId() {
        return id;
    }

    public String getBookId() {
        return bookId;
    }

    public String getMemberId() {
        return memberId;
    }

    public LocalDate getDueOn() {
        return dueOn;
    }

    public LoanStatus getStatus() {
        return status;
    }

    public boolean isOverdue(LocalDate currentDate) {
        return status == LoanStatus.ACTIVE
            && currentDate.isAfter(dueOn);
    }

    public long overdueDays(LocalDate currentDate) {
        LocalDate effectiveDate =
            returnedOn != null ? returnedOn : currentDate;

        return Math.max(
            0,
            ChronoUnit.DAYS.between(dueOn, effectiveDate)
        );
    }

    public void markReturned(LocalDate currentDate) {
        if (status != LoanStatus.ACTIVE) {
            throw new ValidationException(
                "Loan is not active."
            );
        }

        if (currentDate.isBefore(borrowedOn)) {
            throw new ValidationException(
                "Return date precedes borrowing date."
            );
        }

        this.returnedOn = currentDate;
        this.status = LoanStatus.RETURNED;
    }
}

// ============================================================
// 8. INTERFACE: NOTIFICATION CONTRACT
// ============================================================

interface NotificationService {
    void send(String recipient, String message);
}

final class ConsoleNotification implements NotificationService {
    @Override
    public void send(String recipient, String message) {
        System.out.println(
            "[NOTIFICATION] " + recipient + ": " + message
        );
    }
}

final class AuditNotification implements NotificationService {
    @Override
    public void send(String recipient, String message) {
        System.out.println(
            "[AUDIT] " + recipient + ": " + message
        );
    }
}

// ============================================================
// 9. GENERIC REPOSITORY CONTRACT
// ============================================================

interface Repository<T> {
    void save(T entity);

    Optional<T> findById(String id);

    List<T> findAll();
}

// ============================================================
// 10. BOOK REPOSITORY
// ============================================================

final class BookRepository implements Repository<Book> {
    private final Map<String, Book> books = new HashMap<>();

    @Override
    public synchronized void save(Book book) {
        if (books.containsKey(book.getId())) {
            throw new ValidationException(
                "Duplicate book ID."
            );
        }

        books.put(book.getId(), book);
    }

    @Override
    public Optional<Book> findById(String id) {
        return Optional.ofNullable(books.get(id));
    }

    @Override
    public List<Book> findAll() {
        return List.copyOf(books.values());
    }
}

// ============================================================
// 11. MEMBER REPOSITORY
// ============================================================

final class MemberRepository implements Repository<Member> {
    private final Map<String, Member> members = new HashMap<>();

    @Override
    public synchronized void save(Member member) {
        if (members.containsKey(member.getId())) {
            throw new ValidationException(
                "Duplicate member ID."
            );
        }

        members.put(member.getId(), member);
    }

    @Override
    public Optional<Member> findById(String id) {
        return Optional.ofNullable(members.get(id));
    }

    @Override
    public List<Member> findAll() {
        return List.copyOf(members.values());
    }
}

// ============================================================
// 12. LOAN REPOSITORY
// ============================================================

final class LoanRepository implements Repository<Loan> {
    private final Map<String, Loan> loans = new HashMap<>();

    @Override
    public synchronized void save(Loan loan) {
        if (loans.containsKey(loan.getId())) {
            throw new ValidationException(
                "Duplicate loan ID."
            );
        }

        loans.put(loan.getId(), loan);
    }

    @Override
    public Optional<Loan> findById(String id) {
        return Optional.ofNullable(loans.get(id));
    }

    @Override
    public List<Loan> findAll() {
        return List.copyOf(loans.values());
    }

    public List<Loan> activeLoansFor(String memberId) {
        return loans.values().stream()
            .filter(loan ->
                loan.getMemberId().equals(memberId)
                && loan.getStatus() == LoanStatus.ACTIVE
            )
            .toList();
    }

    public List<Loan> overdueLoans(LocalDate currentDate) {
        return loans.values().stream()
            .filter(loan -> loan.isOverdue(currentDate))
            .toList();
    }

    public long countByStatus(LoanStatus status) {
        return loans.values().stream()
            .filter(loan -> loan.getStatus() == status)
            .count();
    }
}

// ============================================================
// 13. IMMUTABLE REPORT RECORD
// ============================================================

record LibraryReport(
    int totalBooks,
    int totalMembers,
    int totalLoans,
    long activeLoans,
    long returnedLoans
) {}

// ============================================================
// 14. APPLICATION SERVICE
// ============================================================

final class LibraryService {
    private final BookRepository books;
    private final MemberRepository members;
    private final LoanRepository loans;
    private final NotificationService notification;

    public LibraryService(
        BookRepository books,
        MemberRepository members,
        LoanRepository loans,
        NotificationService notification
    ) {
        this.books = Objects.requireNonNull(books);
        this.members = Objects.requireNonNull(members);
        this.loans = Objects.requireNonNull(loans);
        this.notification = Objects.requireNonNull(notification);
    }

    public synchronized Loan borrowBook(
        String memberId,
        String bookId,
        LocalDate currentDate
    ) {
        Member member = members.findById(memberId)
            .orElseThrow(() ->
                new ResourceNotFoundException("Member not found.")
            );

        Book book = books.findById(bookId)
            .orElseThrow(() ->
                new ResourceNotFoundException("Book not found.")
            );

        List<Loan> activeLoans =
            loans.activeLoansFor(memberId);

        if (activeLoans.size() >= member.borrowingLimit()) {
            throw new ValidationException(
                "Borrowing limit exceeded."
            );
        }

        if (book.getAvailableCopies() <= 0) {
            throw new BookUnavailableException(
                "Book is unavailable."
            );
        }

        Loan loan = new Loan(
            UUID.randomUUID().toString(),
            bookId,
            memberId,
            currentDate,
            currentDate.plusDays(member.loanPeriod())
        );

        // The service coordinates changes across repositories.
        book.borrow();

        try {
            loans.save(loan);
        } catch (RuntimeException exception) {
            book.returnCopy();
            throw exception;
        }

        notification.send(
            member.getEmail(),
            "Borrowed " + book.getTitle()
                + ". Due date: " + loan.getDueOn()
        );

        return loan;
    }

    public synchronized double returnBook(
        String loanId,
        LocalDate currentDate
    ) {
        Loan loan = loans.findById(loanId)
            .orElseThrow(() ->
                new ResourceNotFoundException("Loan not found.")
            );

        if (loan.getStatus() != LoanStatus.ACTIVE) {
            throw new ValidationException(
                "Loan is already returned."
            );
        }

        Member member = members.findById(loan.getMemberId())
            .orElseThrow(() ->
                new ResourceNotFoundException("Member not found.")
            );

        Book book = books.findById(loan.getBookId())
            .orElseThrow(() ->
                new ResourceNotFoundException("Book not found.")
            );

        double fine = member.calculateFine(
            Math.toIntExact(loan.overdueDays(currentDate))
        );

        book.returnCopy();

        try {
            loan.markReturned(currentDate);
        } catch (RuntimeException exception) {
            book.borrow();
            throw exception;
        }

        notification.send(
            member.getEmail(),
            "Returned " + book.getTitle()
                + ". Fine: " + fine
        );

        return fine;
    }

    public List<Loan> findOverdueLoans(LocalDate currentDate) {
        return loans.overdueLoans(currentDate);
    }

    public List<Book> searchBooks(String keyword) {
        String normalized = keyword.toLowerCase().trim();

        if (normalized.isEmpty()) {
            return Collections.emptyList();
        }

        return books.findAll().stream()
            .filter(book ->
                book.getTitle().toLowerCase().contains(normalized)
                || book.getAuthor().toLowerCase().contains(normalized)
            )
            .toList();
    }

    public LibraryReport generateReport() {
        return new LibraryReport(
            books.findAll().size(),
            members.findAll().size(),
            loans.findAll().size(),
            loans.countByStatus(LoanStatus.ACTIVE),
            loans.countByStatus(LoanStatus.RETURNED)
        );
    }
}

// ============================================================
// 15. MAIN APPLICATION AND TEST CASES
// ============================================================

public class OOPPractice {

    public static void main(String[] args) {

        try {
            BookRepository bookRepository = new BookRepository();
            MemberRepository memberRepository = new MemberRepository();
            LoanRepository loanRepository = new LoanRepository();

            bookRepository.save(
                new Book(
                    "B001",
                    "Java Programming",
                    "Herbert Schildt",
                    BookCategory.PROGRAMMING,
                    5
                )
            );

            bookRepository.save(
                new Book(
                    "B002",
                    "Quantum Physics",
                    "David Griffiths",
                    BookCategory.SCIENCE,
                    3
                )
            );

            memberRepository.save(
                new Student(
                    "M001",
                    "Aarav",
                    "aarav@example.com"
                )
            );

            memberRepository.save(
                new Faculty(
                    "M002",
                    "Dr. Sharma",
                    "sharma@example.com"
                )
            );

            NotificationService notification =
                new ConsoleNotification();

            LibraryService library = new LibraryService(
                bookRepository,
                memberRepository,
                loanRepository,
                notification
            );

            LocalDate today = LocalDate.of(2026, 11, 30);

            System.out.println(
                "--- OBJECT-ORIENTED LIBRARY MANAGEMENT ---"
            );

            Member student = memberRepository.findById("M001")
                .orElseThrow();

            Member faculty = memberRepository.findById("M002")
                .orElseThrow();

            System.out.println(
                "Student borrowing limit: "
                    + student.borrowingLimit()
            );

            System.out.println(
                "Faculty borrowing limit: "
                    + faculty.borrowingLimit()
            );

            System.out.println(
                "Student fine for 5 days: "
                    + student.calculateFine(5)
            );

            System.out.println(
                "Faculty fine for 5 days: "
                    + faculty.calculateFine(5)
            );

            Loan loan = library.borrowBook(
                "M001",
                "B001",
                today
            );

            System.out.println("Created loan: " + loan.getId());
            System.out.println("Due date: " + loan.getDueOn());

            LocalDate overdueDate = loan.getDueOn().plusDays(5);

            System.out.println(
                "Overdue loans: "
                    + library.findOverdueLoans(overdueDate).size()
            );

            double fine = library.returnBook(
                loan.getId(),
                overdueDate
            );

            System.out.println("Calculated fine: " + fine);

            System.out.println("\nSearch results:");

            library.searchBooks("java").forEach(
                System.out::println
            );

            LibraryReport report = library.generateReport();

            System.out.println("\nLibrary report:");
            System.out.println(report);

            // Test successful state transitions.
            if (loan.getStatus() != LoanStatus.RETURNED) {
                throw new AssertionError("Incorrect loan state.");
            }

            if (Math.abs(fine - 5.0) > 0.001) {
                throw new AssertionError("Incorrect fine.");
            }

            // Test duplicate return.
            try {
                library.returnBook(loan.getId(), overdueDate);
            } catch (ValidationException exception) {
                System.out.println(
                    "\nExpected validation: " + exception.getMessage()
                );
            }

            // Test missing resource.
            try {
                library.borrowBook(
                    "UNKNOWN",
                    "B001",
                    today
                );
            } catch (ResourceNotFoundException exception) {
                System.out.println(
                    "Expected lookup failure: " + exception.getMessage()
                );
            }

            // Test invalid object construction.
            try {
                new Book(
                    "",
                    "Invalid Book",
                    "Unknown",
                    BookCategory.SCIENCE,
                    1
                );
            } catch (ValidationException exception) {
                System.out.println(
                    "Expected constructor failure: "
                        + exception.getMessage()
                );
            }

            System.out.println("\nAll tests completed.");

        } catch (LibraryException exception) {
            System.err.println(
                "Application error: " + exception.getMessage()
            );
        }
    }
}
