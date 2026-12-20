import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.Callable;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;

/**
 * Day 118: Threads and concurrent programming with Java 17.
 *
 * ExecutorService manages a pool of reusable worker threads. Callable returns
 * a value, and Future provides access to the result after the task completes.
 */
class Day118ThreadsProcessesAndConcurrentProgramming {
    static long sumSquares(int limit) {
        long total = 0;
        for (int value = 1; value <= limit; value++) {
            total += (long) value * value;
        }
        return total;
    }

    public static void main(String[] args) {
        ExecutorService executor = Executors.newFixedThreadPool(3);
        try {
            List<Callable<String>> ioTasks = new ArrayList<>();
            for (int task = 1; task <= 3; task++) {
                final int taskId = task;
                ioTasks.add(() -> "thread-task-" + taskId + " on " +
                    Thread.currentThread().getName());
            }

            List<Future<String>> ioResults = executor.invokeAll(ioTasks);
            System.out.println("THREAD TASKS");
            for (Future<String> result : ioResults) {
                System.out.println(result.get());
            }

            System.out.println("\nFUTURE CPU TASKS");
            List<Callable<Long>> cpuTasks = List.of(
                () -> sumSquares(10000),
                () -> sumSquares(12000),
                () -> sumSquares(14000)
            );
            List<Future<Long>> cpuResults = executor.invokeAll(cpuTasks);
            int[] limits = {10000, 12000, 14000};

            for (int index = 0; index < cpuResults.size(); index++) {
                long actual = cpuResults.get(index).get();
                long expected = sumSquares(limits[index]);
                if (actual != expected) {
                    throw new AssertionError("incorrect future result");
                }
                System.out.println(limits[index] + " -> " + actual);
            }

            System.out.println("All Day 118 concurrency checks passed.");
        } catch (Exception error) {
            System.err.println("Concurrency failure: " + error.getMessage());
            System.exit(1);
        } finally {
            executor.shutdown();
        }
    }
}
