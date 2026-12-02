import java.util.*;
import java.util.function.*;
import java.util.stream.*;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicLong;

// ---------------------------------------------------------
// 1. ITERABLE FUNDAMENTALS
// ---------------------------------------------------------

public class IterableEnterprise {

    public static void demonstrateFundamentals() {
        List<Integer> numbers = List.of(10, 20, 30, 40);

        Set<Integer> unique = Set.of(1, 2, 3);

        Map<String, Integer> mapping = Map.of(
            "Python", 3,
            "Java", 17
        );

        System.out.println("\n--- Iterable Fundamentals ---");

        for (int number : numbers) {
            System.out.print(number + " ");
        }

        System.out.println("\nSet: " + unique);
        System.out.println("Map: " + mapping);

        Iterator<Integer> iterator = numbers.iterator();

        while (iterator.hasNext()) {
            System.out.println("Iterator value: " + iterator.next());
        }
    }

    // -----------------------------------------------------
    // 2. CUSTOM ITERABLE
    // -----------------------------------------------------

    public static final class NumericRange implements Iterable<Integer> {
        private final int start;
        private final int stop;
        private final int step;

        public NumericRange(int start, int stop, int step) {
            if (step == 0) {
                throw new IllegalArgumentException("Step cannot be zero.");
            }

            if (step > 0 && start > stop) {
                throw new IllegalArgumentException("Invalid positive range.");
            }

            if (step < 0 && start < stop) {
                throw new IllegalArgumentException("Invalid negative range.");
            }

            this.start = start;
            this.stop = stop;
            this.step = step;
        }

        @Override
        public Iterator<Integer> iterator() {
            return new Iterator<>() {
                private int current = start;
                private boolean overflowed;

                @Override
                public boolean hasNext() {
                    return !overflowed &&
                        (step > 0 ? current < stop : current > stop);
                }

                @Override
                public Integer next() {
                    if (!hasNext()) {
                        throw new NoSuchElementException();
                    }

                    int result = current;

                    try {
                        current = Math.addExact(current, step);
                    } catch (ArithmeticException exception) {
                        overflowed = true;
                    }

                    return result;
                }
            };
        }
    }

    // -----------------------------------------------------
    // 3. CUSTOM ITERATOR
    // -----------------------------------------------------

    public static final class Countdown implements Iterator<Integer> {
        private int current;

        public Countdown(int start) {
            if (start < 0) {
                throw new IllegalArgumentException("Start cannot be negative.");
            }

            current = start;
        }

        @Override
        public boolean hasNext() {
            return current >= 0;
        }

        @Override
        public Integer next() {
            if (!hasNext()) {
                throw new NoSuchElementException("Countdown exhausted.");
            }

            return current--;
        }
    }

    // -----------------------------------------------------
    // 4. GENERATOR-LIKE ITERABLE
    // -----------------------------------------------------

    public static Iterable<Long> fibonacci(int limit) {
        if (limit < 0) {
            throw new IllegalArgumentException("Limit cannot be negative.");
        }

        return () -> new Iterator<>() {
            private long previous = 0;
            private long current = 1;
            private int remaining = limit;

            @Override
            public boolean hasNext() {
                return remaining > 0;
            }

            @Override
            public Long next() {
                if (!hasNext()) {
                    throw new NoSuchElementException();
                }

                long result = previous;

                if (current > Long.MAX_VALUE - previous && remaining > 1) {
                    throw new ArithmeticException("Fibonacci overflow.");
                }

                previous = current;
                current += result;
                remaining--;

                return result;
            }
        };
    }

    // -----------------------------------------------------
    // 5. BATCH PROCESSING
    // -----------------------------------------------------

    public static <T> List<List<T>> batch(
        Iterable<T> source,
        int batchSize
    ) {
        Objects.requireNonNull(source);

        if (batchSize <= 0) {
            throw new IllegalArgumentException("Batch size must be positive.");
        }

        List<List<T>> batches = new ArrayList<>();
        List<T> current = new ArrayList<>(batchSize);

        for (T item : source) {
            current.add(item);

            if (current.size() == batchSize) {
                batches.add(List.copyOf(current));
                current.clear();
            }
        }

        if (!current.isEmpty()) {
            batches.add(List.copyOf(current));
        }

        return List.copyOf(batches);
    }

    // -----------------------------------------------------
    // 6. ENTERPRISE DOMAIN MODEL
    // -----------------------------------------------------

    public enum RecordStatus {
        RECEIVED,
        VALIDATED,
        PROCESSED,
        REJECTED
    }

    public record DataRecord(
        long id,
        double value,
        RecordStatus status
    ) {
        public DataRecord {
            if (id <= 0) {
                throw new IllegalArgumentException("ID must be positive.");
            }

            if (!Double.isFinite(value)) {
                throw new IllegalArgumentException("Value must be finite.");
            }

            Objects.requireNonNull(status);
        }
    }

    public record AnalysisResult(
        long count,
        double total,
        double average,
        Double minimum,
        Double maximum
    ) {}

    public static class DuplicateRecordException extends RuntimeException {
        public DuplicateRecordException(String message) {
            super(message);
        }
    }

    // -----------------------------------------------------
    // 7. ITERABLE PROCESSING SERVICE
    // -----------------------------------------------------

    public interface RecordRepository {
        void save(DataRecord record);

        List<DataRecord> findAll();
    }

    public static final class InMemoryRecordRepository
        implements RecordRepository {

        private final Map<Long, DataRecord> records = new LinkedHashMap<>();

        @Override
        public synchronized void save(DataRecord record) {
            Objects.requireNonNull(record);

            if (records.containsKey(record.id())) {
                throw new DuplicateRecordException(
                    "Duplicate record ID: " + record.id()
                );
            }

            records.put(record.id(), record);
        }

        @Override
        public synchronized List<DataRecord> findAll() {
            return List.copyOf(records.values());
        }
    }

    public static final class ProcessingService {
        private final RecordRepository repository;

        public ProcessingService(RecordRepository repository) {
            this.repository = Objects.requireNonNull(repository);
        }

        public AnalysisResult analyze(Iterable<DataRecord> source) {
            Objects.requireNonNull(source);

            long count = 0;
            double total = 0;
            double minimum = Double.POSITIVE_INFINITY;
            double maximum = Double.NEGATIVE_INFINITY;

            for (DataRecord record : source) {
                Objects.requireNonNull(record);

                total += record.value();
                minimum = Math.min(minimum, record.value());
                maximum = Math.max(maximum, record.value());
                count++;
            }

            return new AnalysisResult(
                count,
                total,
                count == 0 ? 0 : total / count,
                count == 0 ? null : minimum,
                count == 0 ? null : maximum
            );
        }

        public void processBatch(Iterable<DataRecord> source) {
            for (DataRecord record : source) {
                repository.save(record);
            }
        }

        public List<DataRecord> findAbove(
            double threshold,
            Iterable<DataRecord> source
        ) {
            if (!Double.isFinite(threshold)) {
                throw new IllegalArgumentException("Invalid threshold.");
            }

            List<DataRecord> result = new ArrayList<>();

            for (DataRecord record : source) {
                if (record.value() > threshold) {
                    result.add(record);
                }
            }

            return List.copyOf(result);
        }
    }

    // -----------------------------------------------------
    // 8. STREAM AND SPLITERATOR
    // -----------------------------------------------------

    public static void demonstrateStreams() {
        List<Integer> values = List.of(1, 2, 3, 4, 5, 6);

        List<Integer> transformed = values.stream()
            .filter(value -> value % 2 == 0)
            .map(value -> value * value)
            .toList();

        int total = values.stream()
            .mapToInt(Integer::intValue)
            .sum();

        Spliterator<Integer> spliterator = values.spliterator();

        System.out.println("\n--- Streams ---");
        System.out.println("Transformed: " + transformed);
        System.out.println("Total: " + total);
        System.out.println("Estimated size: " + spliterator.estimateSize());
        System.out.println("Characteristics: " + spliterator.characteristics());
    }

    // -----------------------------------------------------
    // 9. PARALLEL ITERABLE PROCESSING
    // -----------------------------------------------------

    public static long parallelTotal(List<Integer> values) {
        Objects.requireNonNull(values);

        return values.parallelStream()
            .mapToLong(Integer::longValue)
            .sum();
    }

    // -----------------------------------------------------
    // 10. ASYNCHRONOUS BATCH PROCESSING
    // -----------------------------------------------------

    public static CompletableFuture<Integer> processAsync(
        List<DataRecord> records,
        Executor executor
    ) {
        Objects.requireNonNull(records);
        Objects.requireNonNull(executor);

        return CompletableFuture.supplyAsync(() -> {
            int processed = 0;

            for (DataRecord record : records) {
                if (record.status() == RecordStatus.VALIDATED) {
                    processed++;
                }
            }

            return processed;
        }, executor);
    }

    // -----------------------------------------------------
    // 11. TESTS
    // -----------------------------------------------------

    public static void runTests() {
        assert new NumericRange(1, 6, 1)
            .equals(new NumericRange(1, 6, 1));

        List<Integer> range = new ArrayList<>();

        for (int value : new NumericRange(1, 6, 1)) {
            range.add(value);
        }

        assert range.equals(List.of(1, 2, 3, 4, 5));

        List<Integer> countdown = new ArrayList<>();
        new Countdown(3).forEachRemaining(countdown::add);

        assert countdown.equals(List.of(3, 2, 1, 0));

        List<Long> fibonacciValues = new ArrayList<>();
        fibonacci(7).forEach(fibonacciValues::add);

        assert fibonacciValues.equals(
            List.of(0L, 1L, 1L, 2L, 3L, 5L, 8L)
        );

        assert batch(List.of(1, 2, 3, 4, 5), 2).equals(
            List.of(List.of(1, 2), List.of(3, 4), List.of(5))
        );

        InMemoryRecordRepository repository =
            new InMemoryRecordRepository();

        ProcessingService service = new ProcessingService(repository);

        List<DataRecord> records = List.of(
            new DataRecord(1, 100, RecordStatus.VALIDATED),
            new DataRecord(2, 200, RecordStatus.VALIDATED),
            new DataRecord(3, 300, RecordStatus.PROCESSED)
        );

        AnalysisResult result = service.analyze(records);

        assert result.count() == 3;
        assert result.total() == 600;
        assert result.average() == 200;

        assert service.findAbove(150, records).size() == 2;

        service.processBatch(records);

        assert repository.findAll().size() == 3;

        try {
            repository.save(records.get(0));
            throw new AssertionError("Duplicate must fail.");
        } catch (DuplicateRecordException expected) {
            assert true;
        }

        assert parallelTotal(List.of(1, 2, 3, 4)) == 10;

        try {
            new DataRecord(-1, 100, RecordStatus.RECEIVED);
            throw new AssertionError("Invalid ID must fail.");
        } catch (IllegalArgumentException expected) {
            assert true;
        }

        System.out.println("\nAll Java 17 tests passed.");
    }

    // -----------------------------------------------------
    // 12. MAIN
    // -----------------------------------------------------

    public static void main(String[] args) throws Exception {
        demonstrateFundamentals();

        System.out.println("\n--- Custom Iterable ---");
        new NumericRange(1, 11, 2).forEach(
            value -> System.out.print(value + " ")
        );

        System.out.println("\n\n--- Fibonacci ---");
        fibonacci(10).forEach(
            value -> System.out.print(value + " ")
        );

        System.out.println("\n\n--- Batches ---");
        System.out.println(batch(
            List.of(1, 2, 3, 4, 5, 6),
            2
        ));

        demonstrateStreams();

        System.out.println("\n--- Enterprise Processing ---");

        InMemoryRecordRepository repository =
            new InMemoryRecordRepository();

        ProcessingService service = new ProcessingService(repository);

        List<DataRecord> records = List.of(
            new DataRecord(101, 250, RecordStatus.VALIDATED),
            new DataRecord(102, 350, RecordStatus.VALIDATED),
            new DataRecord(103, 450, RecordStatus.PROCESSED)
        );

        service.processBatch(records);

        System.out.println("Analysis: " + service.analyze(repository.findAll()));
        System.out.println("Above threshold: " +
            service.findAbove(300, records));

        ExecutorService executor = Executors.newFixedThreadPool(2);

        try {
            int processed = processAsync(records, executor).get();
            System.out.println("Validated records: " + processed);
        } finally {
            executor.shutdown();
        }

        runTests();
    }
}
