import java.util.ArrayList;
import java.util.List;
import java.util.logging.Level;
import java.util.logging.Logger;

/**
 * Day 112: Mocking, debugging, and logging in Java 17.
 *
 * The repository interface is a dependency boundary. A fake implementation
 * records calls and returns controlled values, avoiding a live database.
 */
class Day112MockingDebuggingAndLogging {
    interface InventoryRepository {
        int available(String sku);
    }

    static final class FakeInventoryRepository implements InventoryRepository {
        private final int stock;
        private final boolean fail;
        final List<String> calls = new ArrayList<>();

        FakeInventoryRepository(int stock, boolean fail) {
            this.stock = stock;
            this.fail = fail;
        }

        @Override
        public int available(String sku) {
            calls.add(sku);
            if (fail) throw new IllegalStateException("simulated repository failure");
            return stock;
        }
    }

    static boolean reserveStock(
        InventoryRepository repository,
        String sku,
        int quantity,
        Logger logger
    ) {
        if (sku == null || sku.isBlank()) {
            throw new IllegalArgumentException("SKU cannot be empty");
        }
        if (quantity <= 0) {
            throw new IllegalArgumentException("quantity must be positive");
        }

        logger.fine("Checking stock for " + sku);
        int available = repository.available(sku);
        if (available < 0) throw new IllegalStateException("invalid stock count");
        if (available < quantity) {
            logger.info("Insufficient stock for " + sku);
            return false;
        }
        logger.info("Reservation accepted for " + sku);
        return true;
    }

    public static void main(String[] args) {
        Logger logger = Logger.getLogger("inventory");
        logger.setLevel(Level.ALL);

        FakeInventoryRepository available = new FakeInventoryRepository(8, false);
        if (!reserveStock(available, "BOOK-01", 3, logger)) {
            throw new AssertionError("reservation should succeed");
        }
        if (!available.calls.equals(List.of("BOOK-01"))) {
            throw new AssertionError("unexpected call history");
        }

        FakeInventoryRepository lowStock = new FakeInventoryRepository(2, false);
        if (reserveStock(lowStock, "BOOK-01", 3, logger)) {
            throw new AssertionError("low stock should fail");
        }

        FakeInventoryRepository failing = new FakeInventoryRepository(0, true);
        try {
            reserveStock(failing, "BOOK-01", 1, logger);
            throw new AssertionError("expected dependency failure");
        } catch (IllegalStateException expected) {
            logger.log(Level.WARNING, "Expected fake failure captured", expected);
        }

        System.out.println("All Day 112 checks passed.");
    }
}
