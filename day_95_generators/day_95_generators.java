import java.util.ArrayList;
import java.util.Iterator;
import java.util.List;
import java.util.NoSuchElementException;
import java.util.Objects;
import java.util.Optional;
import java.util.function.Function;
import java.util.function.Predicate;
import java.util.stream.StreamSupport;

/*
 * Python Generators: Java 17 Engineering Perspective
 *
 * Compile:
 * javac GeneratorsDemo.java
 *
 * Run:
 * java GeneratorsDemo
 *
 * Uses Java standard-library functionality only.
 */

public class GeneratorsDemo {

    // -----------------------------------------------------
    // 1. Domain model
    // -----------------------------------------------------

    public record Transaction(
        long id,
        double amount,
        String category
    ) {
        public Transaction {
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

            if (category == null || category.isBlank()) {
                throw new IllegalArgumentException(
                    "Category cannot be empty"
                );
            }

            category = category.trim();
        }
    }

    // -----------------------------------------------------
    // 2. Generator abstraction
    //
    // Java does not provide native yield statements.
    // This interface models pull-based lazy production.
    // -----------------------------------------------------

    @FunctionalInterface
    public interface Generator<T> {
        Optional<T> next();
    }

    // -----------------------------------------------------
    // 3. Iterable adapter
    // -----------------------------------------------------

    public static <T> Iterable<T> iterable(
        Generator<T> generator
    ) {
        Objects.requireNonNull(generator);

        return () -> new Iterator<>() {
            private Optional<T> buffered = null;

            private void prepare() {
                if (buffered == null) {
                    buffered = Objects.requireNonNull(generator.next());
                }
            }

            @Override
            public boolean hasNext() {
                prepare();
                return buffered.isPresent();
            }

            @Override
            public T next() {
                prepare();

                if (buffered.isEmpty()) {
                    throw new NoSuchElementException(
                        "Generator exhausted"
                    );
                }

                T value = buffered.get();
                buffered = null;
                return value;
            }
        };
    }

    // -----------------------------------------------------
    // 4. Integer sequence generator
    // -----------------------------------------------------

    public static Generator<Integer> countUpTo(int limit) {
        if (limit < 0) {
            throw new IllegalArgumentException(
                "Limit cannot be negative"
            );
        }

        return new Generator<>() {
            private int current = 1;
            private boolean exhausted = limit == 0;

            @Override
            public Optional<Integer> next() {
                if (exhausted) {
                    return Optional.empty();
                }

                int value = current;

                if (current == limit) {
                    exhausted = true;
                } else {
                    current++;
                }

                return Optional.of(value);
            }
        };
    }

    // -----------------------------------------------------
    // 5. Infinite Fibonacci generator
    // -----------------------------------------------------

    public static Generator<Long> fibonacci() {
        return new Generator<>() {
            private long previous = 0;
            private long current = 1;
            private boolean exhausted = false;

            @Override
            public Optional<Long> next() {
                if (exhausted) {
                    return Optional.empty();
                }

                long result = previous;

                try {
                    long next = Math.addExact(previous, current);
                    previous = current;
                    current = next;
                } catch (ArithmeticException error) {
                    exhausted = true;
                }

                return Optional.of(result);
            }
        };
    }

    // -----------------------------------------------------
    // 6. Prime number generator
    // -----------------------------------------------------

    public static Generator<Long> primes() {
        return new Generator<>() {
            private final List<Long> discovered = new ArrayList<>();
            private long candidate = 2;

            @Override
            public Optional<Long> next() {
                while (true) {
                    long value = candidate;

                    if (candidate == Long.MAX_VALUE) {
                        throw new ArithmeticException(
                            "Prime candidate overflow"
                        );
                    }

                    candidate++;

                    boolean prime = true;

                    for (long divisor : discovered) {
                        if (divisor > value / divisor) {
                            break;
                        }

                        if (value % divisor == 0) {
                            prime = false;
                            break;
                        }
                    }

                    if (prime) {
                        discovered.add(value);
                        return Optional.of(value);
                    }
                }
            }
        };
    }

    // -----------------------------------------------------
    // 7. Lazy map operation
    // -----------------------------------------------------

    public static <T, R> Generator<R> map(
        Generator<T> source,
        Function<T, R> mapper
    ) {
        Objects.requireNonNull(source);
        Objects.requireNonNull(mapper);

        return () -> source.next().map(mapper);
    }

    // -----------------------------------------------------
    // 8. Lazy filter operation
    // -----------------------------------------------------

    public static <T> Generator<T> filter(
        Generator<T> source,
        Predicate<T> predicate
    ) {
        Objects.requireNonNull(source);
        Objects.requireNonNull(predicate);

        return new Generator<>() {
            @Override
            public Optional<T> next() {
                while (true) {
                    Optional<T> value = source.next();

                    if (value.isEmpty()) {
                        return Optional.empty();
                    }

                    if (predicate.test(value.get())) {
                        return value;
                    }
                }
            }
        };
    }

    // -----------------------------------------------------
    // 9. Bounded generator
    // -----------------------------------------------------

    public static <T> Generator<T> take(
        Generator<T> source,
        int count
    ) {
        if (count < 0) {
            throw new IllegalArgumentException(
                "Count cannot be negative"
            );
        }

        return new Generator<>() {
            private int produced = 0;

            @Override
            public Optional<T> next() {
                if (produced >= count) {
                    return Optional.empty();
                }

                Optional<T> value = source.next();

                if (value.isPresent()) {
                    produced++;
                }

                return value;
            }
        };
    }

    // -----------------------------------------------------
    // 10. Transaction stream
    // -----------------------------------------------------

    public static Generator<Transaction> transactionStream(
        List<Transaction> transactions,
        double minimum
    ) {
        if (!Double.isFinite(minimum) || minimum < 0) {
            throw new IllegalArgumentException(
                "Invalid minimum amount"
            );
        }

        Iterator<Transaction> iterator = transactions.iterator();

        return () -> {
            while (iterator.hasNext()) {
                Transaction transaction = iterator.next();

                if (transaction.amount() >= minimum) {
                    return Optional.of(transaction);
                }
            }

            return Optional.empty();
        };
    }

    // -----------------------------------------------------
    // 11. Generator-based batch processing
    // -----------------------------------------------------

    public static <T> Generator<List<T>> batches(
        Generator<T> source,
        int batchSize
    ) {
        if (batchSize <= 0) {
            throw new IllegalArgumentException(
                "Batch size must be positive"
            );
        }

        return () -> {
            List<T> batch = new ArrayList<>(batchSize);

            while (batch.size() < batchSize) {
                Optional<T> value = source.next();

                if (value.isEmpty()) {
                    break;
                }

                batch.add(value.get());
            }

            return batch.isEmpty()
                ? Optional.empty()
                : Optional.of(List.copyOf(batch));
        };
    }

    // -----------------------------------------------------
    // 12. Generator consumption
    // -----------------------------------------------------

    public static <T> List<T> collect(Generator<T> source) {
        List<T> result = new ArrayList<>();

        Optional<T> value;

        while ((value = source.next()).isPresent()) {
            result.add(value.get());
        }

        return result;
    }

    // -----------------------------------------------------
    // 13. Tests
    // -----------------------------------------------------

    private static void runTests() {
        if (!collect(countUpTo(5)).equals(
            List.of(1, 2, 3, 4, 5)
        )) {
            throw new AssertionError("Integer generator failed");
        }

        if (!collect(take(fibonacci(), 7)).equals(
            List.of(0L, 1L, 1L, 2L, 3L, 5L, 8L)
        )) {
            throw new AssertionError("Fibonacci failed");
        }

        if (!collect(take(primes(), 6)).equals(
            List.of(2L, 3L, 5L, 7L, 11L, 13L)
        )) {
            throw new AssertionError("Prime generator failed");
        }

        Generator<Integer> pipeline = map(
            filter(countUpTo(10), value -> value % 2 == 0),
            value -> value * value
        );

        if (!collect(pipeline).equals(
            List.of(4, 16, 36, 64, 100)
        )) {
            throw new AssertionError("Pipeline failed");
        }

        if (!collect(batches(countUpTo(5), 2)).equals(
            List.of(
                List.of(1, 2),
                List.of(3, 4),
                List.of(5)
            )
        )) {
            throw new AssertionError("Batch processing failed");
        }

        List<Transaction> transactions = List.of(
            new Transaction(1, 1000, "Cloud"),
            new Transaction(2, 200, "Software"),
            new Transaction(3, 5000, "Security")
        );

        if (collect(transactionStream(transactions, 1000)).size() != 2) {
            throw new AssertionError("Transaction stream failed");
        }

        boolean rejected = false;

        try {
            countUpTo(-1);
        } catch (IllegalArgumentException error) {
            rejected = true;
        }

        if (!rejected) {
            throw new AssertionError("Invalid limit accepted");
        }

        rejected = false;

        try {
            new Transaction(0, -100, "Cloud");
        } catch (IllegalArgumentException error) {
            rejected = true;
        }

        if (!rejected) {
            throw new AssertionError("Invalid transaction accepted");
        }

        System.out.println("All Java 17 generator tests passed.");
    }

    // -----------------------------------------------------
    // 14. Application
    // -----------------------------------------------------

    public static void main(String[] args) {
        System.out.println("1. Integer generator:");
        System.out.println(collect(countUpTo(5)));

        System.out.println("\n2. Fibonacci:");
        System.out.println(collect(take(fibonacci(), 10)));

        System.out.println("\n3. Prime numbers:");
        System.out.println(collect(take(primes(), 10)));

        System.out.println("\n4. Lazy transformation:");

        Generator<Integer> pipeline = map(
            filter(countUpTo(20), value -> value % 2 == 0),
            value -> value * value
        );

        System.out.println(collect(pipeline));

        System.out.println("\n5. Transaction processing:");

        List<Transaction> transactions = List.of(
            new Transaction(1, 1500, "Cloud"),
            new Transaction(2, 250, "Software"),
            new Transaction(3, 5000, "Security"),
            new Transaction(4, 1200, "Research")
        );

        Generator<Transaction> selected =
            transactionStream(transactions, 1000);

        for (Transaction transaction : iterable(selected)) {
            System.out.println(transaction);
        }

        System.out.println("\n6. Batch processing:");

        Generator<List<Integer>> batchGenerator =
            batches(countUpTo(10), 3);

        for (List<Integer> batch : iterable(batchGenerator)) {
            System.out.println(batch);
        }

        System.out.println("\n7. Stream to Java Stream API:");

        var total = StreamSupport.stream(
            iterable(countUpTo(100)).spliterator(),
            false
        ).mapToLong(Integer::longValue).sum();

        System.out.println("Sum: " + total);

        System.out.println("\n8. Tests:");
        runTests();
    }
}
