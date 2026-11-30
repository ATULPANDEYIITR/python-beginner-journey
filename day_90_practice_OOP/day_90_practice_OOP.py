from __future__ import annotations

from abc import ABC, abstractmethod
from dataclasses import dataclass, field
from datetime import date, timedelta
from enum import Enum
from typing import Optional
import json
import logging
from pathlib import Path


logging.basicConfig(
    level=logging.INFO,
    format="%(levelname)s: %(message)s"
)
logger = logging.getLogger(__name__)


# ============================================================
# 1. ENUMS: Represent fixed domain states
# ============================================================

class MemberType(Enum):
    STUDENT = "student"
    FACULTY = "faculty"


class LoanStatus(Enum):
    ACTIVE = "active"
    RETURNED = "returned"
    OVERDUE = "overdue"


class BookCategory(Enum):
    PROGRAMMING = "programming"
    SCIENCE = "science"
    BUSINESS = "business"


# ============================================================
# 2. CUSTOM EXCEPTIONS
# ============================================================

class LibraryError(Exception):
    """Base exception for library operations."""


class ValidationError(LibraryError):
    pass


class BookUnavailableError(LibraryError):
    pass


class MemberNotFoundError(LibraryError):
    pass


class LoanNotFoundError(LibraryError):
    pass


# ============================================================
# 3. ENCAPSULATION: Book class
# ============================================================

class Book:
    def __init__(
        self,
        book_id: str,
        title: str,
        author: str,
        category: BookCategory,
        copies: int
    ):
        if not book_id.strip():
            raise ValidationError("Book ID cannot be empty.")

        if not title.strip() or not author.strip():
            raise ValidationError("Title and author are required.")

        if copies < 0:
            raise ValidationError("Copies cannot be negative.")

        self._book_id = book_id
        self._title = title
        self._author = author
        self._category = category
        self._total_copies = copies
        self._available_copies = copies

    @property
    def book_id(self) -> str:
        return self._book_id

    @property
    def title(self) -> str:
        return self._title

    @property
    def author(self) -> str:
        return self._author

    @property
    def category(self) -> BookCategory:
        return self._category

    @property
    def available_copies(self) -> int:
        return self._available_copies

    def borrow(self) -> None:
        if self._available_copies <= 0:
            raise BookUnavailableError(
                f"No available copies of {self.title}."
            )

        self._available_copies -= 1

    def return_copy(self) -> None:
        if self._available_copies >= self._total_copies:
            raise ValidationError("All copies are already available.")

        self._available_copies += 1

    def __str__(self) -> str:
        return (
            f"{self.title} by {self.author} "
            f"({self.available_copies}/{self._total_copies} available)"
        )


# ============================================================
# 4. ABSTRACTION: Abstract member class
# ============================================================

@dataclass
class Member(ABC):
    member_id: str
    name: str
    email: str

    def __post_init__(self):
        if not self.member_id.strip():
            raise ValidationError("Member ID is required.")

        if not self.name.strip():
            raise ValidationError("Member name is required.")

        if "@" not in self.email:
            raise ValidationError("Invalid email address.")

    @property
    @abstractmethod
    def borrowing_limit(self) -> int:
        pass

    @property
    @abstractmethod
    def loan_period(self) -> int:
        pass

    def calculate_fine(self, overdue_days: int) -> float:
        if overdue_days <= 0:
            return 0.0

        return round(overdue_days * 2.0, 2)


# ============================================================
# 5. INHERITANCE: Specialized member classes
# ============================================================

@dataclass
class Student(Member):

    @property
    def borrowing_limit(self) -> int:
        return 3

    @property
    def loan_period(self) -> int:
        return 14

    def calculate_fine(self, overdue_days: int) -> float:
        return round(max(0, overdue_days) * 1.0, 2)


@dataclass
class Faculty(Member):

    @property
    def borrowing_limit(self) -> int:
        return 10

    @property
    def loan_period(self) -> int:
        return 30

    def calculate_fine(self, overdue_days: int) -> float:
        return round(max(0, overdue_days) * 0.5, 2)


# ============================================================
# 6. COMPOSITION: Loan contains borrowing information
# ============================================================

@dataclass
class Loan:
    loan_id: str
    book_id: str
    member_id: str
    borrowed_on: date
    due_on: date
    status: LoanStatus = LoanStatus.ACTIVE
    returned_on: Optional[date] = None

    def is_overdue(self, current_date: date) -> bool:
        return (
            self.status == LoanStatus.ACTIVE
            and current_date > self.due_on
        )

    def overdue_days(self, current_date: date) -> int:
        if self.status == LoanStatus.RETURNED:
            effective_date = self.returned_on or current_date
        else:
            effective_date = current_date

        return max(0, (effective_date - self.due_on).days)


# ============================================================
# 7. POLYMORPHISM: Notification abstraction
# ============================================================

class NotificationService(ABC):

    @abstractmethod
    def send(self, recipient: str, message: str) -> None:
        pass


class ConsoleNotification(NotificationService):

    def send(self, recipient: str, message: str) -> None:
        print(f"[NOTIFICATION] To: {recipient} | {message}")


class AuditNotification(NotificationService):

    def send(self, recipient: str, message: str) -> None:
        logger.info("Notification for %s: %s", recipient, message)


# ============================================================
# 8. REPOSITORY: Central object storage
# ============================================================

@dataclass
class LibraryRepository:
    books: dict[str, Book] = field(default_factory=dict)
    members: dict[str, Member] = field(default_factory=dict)
    loans: dict[str, Loan] = field(default_factory=dict)

    def add_book(self, book: Book) -> None:
        if book.book_id in self.books:
            raise ValidationError("Duplicate book ID.")

        self.books[book.book_id] = book

    def add_member(self, member: Member) -> None:
        if member.member_id in self.members:
            raise ValidationError("Duplicate member ID.")

        self.members[member.member_id] = member


# ============================================================
# 9. SERVICE CLASS: Business logic
# ============================================================

class LibraryService:

    def __init__(
        self,
        repository: LibraryRepository,
        notification: NotificationService
    ):
        self.repository = repository
        self.notification = notification

    def borrow_book(
        self,
        member_id: str,
        book_id: str,
        current_date: date
    ) -> Loan:

        member = self.repository.members.get(member_id)
        book = self.repository.books.get(book_id)

        if member is None:
            raise MemberNotFoundError(member_id)

        if book is None:
            raise ValidationError(f"Unknown book: {book_id}")

        active_loans = [
            loan for loan in self.repository.loans.values()
            if loan.member_id == member_id
            and loan.status == LoanStatus.ACTIVE
        ]

        if len(active_loans) >= member.borrowing_limit:
            raise ValidationError("Borrowing limit exceeded.")

        if book.available_copies <= 0:
            raise BookUnavailableError(book.title)

        # Validate before changing state.
        book.borrow()

        loan_id = f"L{len(self.repository.loans) + 1:04d}"

        loan = Loan(
            loan_id=loan_id,
            book_id=book_id,
            member_id=member_id,
            borrowed_on=current_date,
            due_on=current_date + timedelta(days=member.loan_period)
        )

        self.repository.loans[loan_id] = loan

        self.notification.send(
            member.email,
            f"Borrowed {book.title}. Due date: {loan.due_on}"
        )

        return loan

    def return_book(
        self,
        loan_id: str,
        current_date: date
    ) -> float:

        loan = self.repository.loans.get(loan_id)

        if loan is None:
            raise LoanNotFoundError(loan_id)

        if loan.status != LoanStatus.ACTIVE:
            raise ValidationError("Loan is not active.")

        member = self.repository.members[loan.member_id]
        book = self.repository.books[loan.book_id]

        fine = member.calculate_fine(
            loan.overdue_days(current_date)
        )

        # Both domain objects are updated as one logical operation.
        book.return_copy()
        loan.status = LoanStatus.RETURNED
        loan.returned_on = current_date

        self.notification.send(
            member.email,
            f"Returned {book.title}. Fine: {fine:.2f}"
        )

        return fine

    def get_overdue_loans(
        self,
        current_date: date
    ) -> list[Loan]:

        return [
            loan for loan in self.repository.loans.values()
            if loan.is_overdue(current_date)
        ]

    def search_books(self, keyword: str) -> list[Book]:
        keyword = keyword.strip().casefold()

        if not keyword:
            return []

        return [
            book for book in self.repository.books.values()
            if keyword in book.title.casefold()
            or keyword in book.author.casefold()
        ]

    def generate_report(self) -> dict:
        return {
            "total_books": len(self.repository.books),
            "total_members": len(self.repository.members),
            "total_loans": len(self.repository.loans),
            "active_loans": sum(
                loan.status == LoanStatus.ACTIVE
                for loan in self.repository.loans.values()
            ),
            "returned_loans": sum(
                loan.status == LoanStatus.RETURNED
                for loan in self.repository.loans.values()
            )
        }


# ============================================================
# 10. FILE HANDLING: Export library report
# ============================================================

def export_report(report: dict, filename: str) -> None:
    path = Path(filename)

    if path.suffix.lower() != ".json":
        raise ValidationError("Only JSON report files are supported.")

    # UTF-8 JSON output with explicit error handling.
    with path.open("w", encoding="utf-8") as file:
        json.dump(report, file, indent=4)


# ============================================================
# 11. EXECUTABLE APPLICATION AND TESTS
# ============================================================

def run_application() -> None:

    repository = LibraryRepository()

    repository.add_book(
        Book(
            "B001",
            "Python Programming",
            "Mark Lutz",
            BookCategory.PROGRAMMING,
            5
        )
    )

    repository.add_book(
        Book(
            "B002",
            "Introduction to Quantum Mechanics",
            "David Griffiths",
            BookCategory.SCIENCE,
            3
        )
    )

    repository.add_member(
        Student(
            "M001",
            "Aarav",
            "aarav@example.com"
        )
    )

    repository.add_member(
        Faculty(
            "M002",
            "Dr. Sharma",
            "sharma@example.com"
        )
    )

    notification = ConsoleNotification()

    service = LibraryService(repository, notification)

    today = date(2026, 11, 30)

    print("\n--- OBJECT-ORIENTED LIBRARY SYSTEM ---")

    # Demonstrate encapsulation and object interaction.
    book = repository.books["B001"]
    print("\nBook:", book)

    # Demonstrate polymorphism through inherited policies.
    student = repository.members["M001"]
    faculty = repository.members["M002"]

    print("\nStudent borrowing limit:", student.borrowing_limit)
    print("Faculty borrowing limit:", faculty.borrowing_limit)

    print(
        "Student fine for 5 days:",
        student.calculate_fine(5)
    )

    print(
        "Faculty fine for 5 days:",
        faculty.calculate_fine(5)
    )

    # Demonstrate service operations.
    loan = service.borrow_book(
        "M001",
        "B001",
        today
    )

    print("\nCreated loan:", loan.loan_id)
    print("Due date:", loan.due_on)

    # Demonstrate overdue processing.
    overdue_date = loan.due_on + timedelta(days=5)

    overdue = service.get_overdue_loans(overdue_date)
    print("\nOverdue loans:", len(overdue))

    # Demonstrate return and fine calculation.
    fine = service.return_book(
        loan.loan_id,
        overdue_date
    )

    print("Calculated fine:", fine)

    # Demonstrate search.
    results = service.search_books("python")

    print("\nSearch results:")
    for result in results:
        print(result)

    # Demonstrate error handling.
    try:
        service.borrow_book(
            "UNKNOWN",
            "B001",
            today
        )
    except LibraryError as error:
        print("\nExpected error:", error)

    # Demonstrate duplicate protection.
    try:
        repository.add_book(
            Book(
                "B001",
                "Duplicate",
                "Unknown",
                BookCategory.SCIENCE,
                1
            )
        )
    except ValidationError as error:
        print("Duplicate validation:", error)

    # Demonstrate reporting.
    report = service.generate_report()

    print("\nLibrary report:")
    print(json.dumps(report, indent=4))

    export_report(report, "library_report.json")

    print("\nReport exported successfully.")

    # Basic automated assertions.
    assert repository.books["B001"].available_copies == 5
    assert loan.status == LoanStatus.RETURNED
    assert fine == 5.0
    assert report["active_loans"] == 0
    assert report["returned_loans"] == 1

    print("\nAll assertions passed.")


if __name__ == "__main__":
    try:
        run_application()
    except (OSError, LibraryError) as error:
        logger.error("Application failure: %s", error)
