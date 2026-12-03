import java.util.ArrayList;
import java.util.Collections;
import java.util.Iterator;
import java.util.List;
import java.util.Map;
import java.util.NoSuchElementException;
import java.util.Objects;
import java.util.Set;
import java.util.TreeSet;
import java.util.function.Predicate;
import java.util.stream.Collectors;
import java.util.stream.StreamSupport;

/*
 * ITERATORS IN JAVA 17
 *
 * Covers:
 * - Iterable and Iterator interfaces
 * - Custom iterators
 * - Generic iterator design
 * - Iterator state management
 * - ListIterator
 * - Spliterator
 * - Streams
 * - Lazy processing
 * - Iterator removal
 * - Fail-fast behavior
 * - Enterprise transaction processing
 * - Validation and testing
 */

public class Main {

    // ========================================================
    // 1. DOMAIN TYPES
    // ========================================================

    enum TransactionStatus {
        PENDING,
        APPROVED,
        REJECTED
    }

    record Transaction(
        long id,
        double amount,
        String category,
        TransactionStatus status
    ) {
        Transaction {
            if (id <= 0) {
                throw new IllegalArgumentException(
                    "Transaction ID must be positive"
                );
            }

            if (!Double.isFinite(amount) || amount < 0) {
                throw new IllegalArgumentException(
                    "Invalid transaction amount"
                );
            }

            Objects.requireNonNull(category);
            Objects.requireNonNull(status);
        }
    }

    // ========================================================
    // 2. CUSTOM ITERATOR
    // ========================================================

    static final class NumericRange implements Iterable<Integer> {

        private final int start;
        private final int stop;
        private final int step;

        NumericRange(int start, int stop, int step) {
            if (step == 0) {
                throw new IllegalArgumentException(
                    "Step cannot be zero"
                );
            }

            if (step > 0 && start > stop) {
                throw new IllegalArgumentException(
                    "Invalid ascending range"
                );
            }

            if (step < 0 && start < stop) {
                throw new IllegalArgumentException(
                    "Invalid descending range"
                );
            }

            this.start = start;
            this.stop = stop;
            this.step = step;
        }

        @Override
        public Iterator<Integer> iterator() {
            return new Iterator<>() {

                private int current = start;
                private boolean exhausted;

                @Override
                public boolean hasNext() {
                    if (exhausted) {
                        return false;
                    }

                    return step > 0
                        ? current < stop
                        : current > stop;
                }

                @Override
                public Integer next() {
                    if (!hasNext()) {
                        exhausted = true;
                        throw new NoSuchElementException(
                            "Iterator exhausted"
                        );
                    }

                    int value = current;

                    // Long arithmetic prevents intermediate int overflow.
                    long nextValue = (long) current + step;

                    if (
                        nextValue > Integer.MAX_VALUE ||
                        nextValue < Integer.MIN_VALUE
                    ) {
                        exhausted = true;
                    } else {
                        current = (int) nextValue;
                    }

                    return value;
                }
            };
        }
    }

    // ========================================================
    // 3. GENERIC FILTERING ITERATOR
    // ========================================================

    static final class FilteringIterator<T> implements Iterator<T> {

        private final Iterator<T> source;
        private final Predicate<T> predicate;

        private T nextValue;
        private boolean prepared;
        private boolean finished;

        FilteringIterator(
            Iterator<T> source,
            Predicate<T> predicate
        ) {
            this.source = Objects.requireNonNull(source);
            this.predicate = Objects.requireNonNull(predicate);
        }

        private void prepare() {
            if (prepared || finished) {
                return;
            }

            while (source.hasNext()) {
                T candidate = source.next();

                if (predicate.test(candidate)) {
                    nextValue = candidate;
                    prepared = true;
                    return;
                }
            }

            finished = true;
        }

        @Override
        public boolean hasNext() {
            prepare();
            return prepared;
        }

        @Override
        public T next() {
            if (!hasNext()) {
                throw new NoSuchElementException();
            }

            T result = nextValue;

            nextValue = null;
            prepared = false;

            return result;
        }
    }

    // ========================================================
    // 4. TRANSACTION SERVICE
    // ========================================================

    static final class TransactionService {

        private final List<Transaction> transactions;

        TransactionService(List<Transaction> transactions) {
            this.transactions = List.copyOf(transactions);
        }

        Iterable<Transaction> eligibleTransactions(double threshold) {
            if (!Double.isFinite(threshold) || threshold < 0) {
                throw new IllegalArgumentException(
                    "Invalid threshold"
                );
            }

            return () -> new FilteringIterator<>(
                transactions.iterator(),
                transaction ->
                    transaction.amount() >= threshold &&
                    transaction.status() == TransactionStatus.PENDING
            );
        }

        double calculateEligibleTotal(double threshold) {
            double total = 0;

            for (Transaction transaction :
                eligibleTransactions(threshold)) {

                total += transaction.amount();
            }

            return total;
        }
    }

    // ========================================================
    // 5. BASIC ITERATION
    // ========================================================

    static void demonstrateBasicIteration() {
        System.out.println("\n1. BASIC ITERATION");

        List<Integer> values = List.of(10, 20, 30, 40);

        Iterator<Integer> iterator = values.iterator();

        while (iterator.hasNext()) {
            System.out.println(iterator.next());
        }

        // Calling next() after exhaustion throws an exception.
    }

    // ========================================================
    // 6. REUSABLE ITERABLE
    // ========================================================

    static void demonstrateReusableIterable() {
        System.out.println("\n2. REUSABLE ITERABLE");

        NumericRange range = new NumericRange(1, 6, 1);

        for (int value : range) {
            System.out.print(value + " ");
        }

        System.out.println();

        for (int value : range) {
            System.out.print(value + " ");
        }

        System.out.println();
    }

    // ========================================================
    // 7. CUSTOM FILTERING
    // ========================================================

    static void demonstrateFiltering() {
        System.out.println("\n3. FILTERING ITERATOR");

        List<Integer> values = List.of(
            1, 2, 3, 4, 5, 6, 7, 8, 9, 10
        );

        Iterator<Integer> evenNumbers = new FilteringIterator<>(
            values.iterator(),
            value -> value % 2 == 0
        );

        while (evenNumbers.hasNext()) {
            System.out.println(evenNumbers.next());
        }
    }

    // ========================================================
    // 8. TRANSACTION PROCESSING
    // ========================================================

    static void demonstrateTransactions() {
        System.out.println("\n4. ENTERPRISE TRANSACTION PROCESSING");

        List<Transaction> transactions = List.of(
            new Transaction(
                101, 250, "Software", TransactionStatus.PENDING
            ),
            new Transaction(
                102, 1500, "Infrastructure", TransactionStatus.PENDING
            ),
            new Transaction(
                103, 75, "Office", TransactionStatus.APPROVED
            ),
            new Transaction(
                104, 3500, "Security", TransactionStatus.PENDING
            ),
            new Transaction(
                105, 900, "Research", TransactionStatus.REJECTED
            )
        );

        TransactionService service =
            new TransactionService(transactions);

        for (Transaction transaction :
            service.eligibleTransactions(500)) {

            System.out.println(transaction);
        }

        System.out.println(
            "Eligible total: " +
            service.calculateEligibleTotal(500)
        );
    }

    // ========================================================
    // 9. LIST ITERATOR
    // ========================================================

    static void demonstrateListIterator() {
        System.out.println("\n5. LIST ITERATOR");

        List<String> languages = new ArrayList<>(
            List.of("Python", "Java", "C++")
        );

        ListIterator<String> iterator = languages.listIterator();

        while (iterator.hasNext()) {
            String language = iterator.next();

            if (language.equals("Java")) {
                iterator.set("Java 17");
            }
        }

        iterator.add("JavaScript");

        System.out.println(languages);

        while (iterator.hasPrevious()) {
            System.out.println(iterator.previous());
        }
    }

    // ========================================================
    // 10. ITERATOR REMOVAL
    // ========================================================

    static void demonstrateRemoval() {
        System.out.println("\n6. ITERATOR REMOVAL");

        List<Integer> values = new ArrayList<>(
            List.of(1, 2, 3, 4, 5, 6)
        );

        Iterator<Integer> iterator = values.iterator();

        while (iterator.hasNext()) {
            int value = iterator.next();

            if (value % 2 == 0) {
                iterator.remove();
            }
        }

        System.out.println("Remaining:", values);
    }

    // ========================================================
    // 11. SPLITERATOR
    // ========================================================

    static void demonstrateSpliterator() {
        System.out.println("\n7. SPLITERATOR");

        List<Integer> values = List.of(
            10, 20, 30, 40, 50, 60
        );

        var spliterator = values.spliterator();

        System.out.println("Estimated size: " +
            spliterator.estimateSize());

        spliterator.tryAdvance(
            value -> System.out.println("First: " + value)
        );

        var secondHalf = spliterator.trySplit();

        System.out.println("Remaining partition:");

        spliterator.forEachRemaining(System.out::println);

        if (secondHalf != null) {
            System.out.println("Split partition:");

            secondHalf.forEachRemaining(System.out::println);
        }
    }

    // ========================================================
    // 12. STREAM PROCESSING
    // ========================================================

    static void demonstrateStreams() {
        System.out.println("\n8. STREAM PROCESSING");

        List<Integer> numbers = List.of(
            1, 2, 3, 4, 5, 6, 7, 8, 9, 10
        );

        List<Integer> results = numbers.stream()
            .filter(value -> value % 2 == 0)
            .map(value -> value * value)
            .collect(Collectors.toList());

        System.out.println(results);

        long count = numbers.stream()
            .filter(value -> value > 5)
            .count();

        System.out.println("Values greater than five: " + count);
    }

    // ========================================================
    // 13. FAIL-FAST ITERATION
    // ========================================================

    static void demonstrateFailFast() {
        System.out.println("\n9. FAIL-FAST BEHAVIOR");

        List<Integer> values = new ArrayList<>(
            List.of(1, 2, 3, 4)
        );

        try {
            for (Integer value : values) {
                if (value == 2) {
                    values.add(5);
                }
            }
        } catch (java.util.ConcurrentModificationException error) {
            System.out.println(
                "Concurrent structural modification detected"
            );
        }

        // Fail-fast detection is best-effort, not a thread-safety guarantee.
    }

    // ========================================================
    // 14. SORTED SET ITERATION
    // ========================================================

    static void demonstrateSortedIteration() {
        System.out.println("\n10. SORTED ITERATION");

        Set<Integer> values = new TreeSet<>(
            List.of(50, 10, 40, 20, 30)
        );

        for (int value : values) {
            System.out.println(value);
        }
    }

    // ========================================================
    // 15. STREAMSUPPORT
    // ========================================================

    static void demonstrateSpliteratorStream() {
        System.out.println("\n11. STREAM FROM ITERABLE");

        Iterable<Integer> range = new NumericRange(1, 6, 1);

        long sum = StreamSupport.stream(
            range.spliterator(),
            false
        ).mapToLong(Integer::longValue).sum();

        System.out.println("Sum: " + sum);
    }

    // ========================================================
    // 16. PERFORMANCE
    // ========================================================

    static void demonstratePerformance() {
        System.out.println("\n12. PERFORMANCE");

        NumericRange range = new NumericRange(
            1, 100001, 1
        );

        long start = System.nanoTime();

        long total = 0;

        for (int value : range) {
            total += value;
        }

        long elapsed = System.nanoTime() - start;

        System.out.println("Total: " + total);
        System.out.println("Nanoseconds: " + elapsed);
    }

    // ========================================================
    // 17. TESTING
    // ========================================================

    static void runTests() {
        System.out.println("\n13. TESTS");

        List<Integer> values = new ArrayList<>();

        for (int value : new NumericRange(1, 5, 1)) {
            values.add(value);
        }

        if (!values.equals(List.of(1, 2, 3, 4))) {
            throw new AssertionError("Ascending range failed");
        }

        values.clear();

        for (int value : new NumericRange(5, 0, -1)) {
            values.add(value);
        }

        if (!values.equals(List.of(5, 4, 3, 2, 1))) {
            throw new AssertionError("Descending range failed");
        }

        Iterator<Integer> iterator = List.of(1).iterator();

        if (iterator.next() != 1) {
            throw new AssertionError("Iterator value failed");
        }

        try {
            iterator.next();
            throw new AssertionError("Expected exhaustion");
        } catch (NoSuchElementException expected) {
            // Expected failure state.
        }

        System.out.println("All tests passed.");
    }

    // ========================================================
    // 18. MAIN
    // ========================================================

    public static void main(String[] args) {
        try {
            demonstrateBasicIteration();
            demonstrateReusableIterable();
            demonstrateFiltering();
            demonstrateTransactions();
            demonstrateListIterator();
            demonstrateRemoval();
            demonstrateSpliterator();
            demonstrateStreams();
            demonstrateFailFast();
            demonstrateSortedIteration();
            demonstrateSpliteratorStream();
            demonstratePerformance();
            runTests();

        } catch (RuntimeException error) {
            System.err.println(
                "Execution failed: " + error.getMessage()
            );

            throw error;
        }
    }
}
