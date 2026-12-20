import java.util.List;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;

/**
 * Day 119: Asynchronous programming with Java 17 CompletableFuture.
 *
 * CompletableFuture provides composition methods for asynchronous results.
 * This example combines independent operations, handles a timeout, and
 * collects results without blocking after every individual submission.
 */
class Day119AsynchronousPythonWithAsyncio {
    static String fetchItem(int id) {
        try {
            Thread.sleep(20);
        } catch (InterruptedException error) {
            Thread.currentThread().interrupt();
            throw new IllegalStateException("operation interrupted", error);
        }
        return "item-" + id;
    }

    public static void main(String[] args) {
        ExecutorService executor = Executors.newFixedThreadPool(3);
        try {
            System.out.println("CONCURRENT COMPLETABLE FUTURES");
            List<CompletableFuture<String>> futures = List.of(
                CompletableFuture.supplyAsync(() -> fetchItem(1), executor),
                CompletableFuture.supplyAsync(() -> fetchItem(2), executor),
                CompletableFuture.supplyAsync(() -> fetchItem(3), executor),
                CompletableFuture.supplyAsync(() -> fetchItem(4), executor),
                CompletableFuture.supplyAsync(() -> fetchItem(5), executor)
            );

            CompletableFuture<Void> all = CompletableFuture.allOf(
                futures.toArray(new CompletableFuture[0])
            );
            all.join();

            List<String> results = futures.stream()
                .map(CompletableFuture::join)
                .toList();

            results.forEach(System.out::println);
            if (results.size() != 5 || !results.get(0).equals("item-1")) {
                throw new AssertionError("unexpected asynchronous results");
            }

            System.out.println("\nTIMEOUT HANDLING");
            CompletableFuture<String> slow = CompletableFuture.supplyAsync(() -> {
                try {
                    Thread.sleep(200);
                } catch (InterruptedException error) {
                    Thread.currentThread().interrupt();
                }
                return "finished";
            }, executor);

            try {
                slow.orTimeout(20, TimeUnit.MILLISECONDS).join();
                throw new AssertionError("expected timeout");
            } catch (java.util.concurrent.CompletionException expected) {
                System.out.println("Slow operation timed out: " +
                    expected.getCause().getClass().getSimpleName());
            }

            System.out.println("All Day 119 async checks passed.");
        } catch (Exception error) {
            System.err.println("Async demonstration failed: " + error.getMessage());
            System.exit(1);
        } finally {
            executor.shutdownNow();
        }
    }
}
