import java.util.HashMap;
import java.util.Map;

/**
 * Day 110: Unit testing concepts in Java 17.
 *
 * This file uses a compact test harness so it compiles with only the JDK.
 * A production Java project can replace it with JUnit 5 @Test methods,
 * @BeforeEach fixtures, assertEquals, and assertThrows.
 */
class Day110UnitTestingWithUnittest {
    static final class ShoppingCart {
        private static final class Item {
            final double price;
            int quantity;
            Item(double price, int quantity) {
                this.price = price;
                this.quantity = quantity;
            }
        }

        private final Map<String, Item> items = new HashMap<>();

        void addItem(String name, double price, int quantity) {
            if (name == null || name.isBlank()) {
                throw new IllegalArgumentException("empty item name");
            }
            if (!Double.isFinite(price) || price < 0 || quantity <= 0) {
                throw new IllegalArgumentException("invalid item values");
            }

            Item existing = items.get(name);
            if (existing != null && existing.price != price) {
                throw new IllegalArgumentException("conflicting unit price");
            }
            if (existing == null) items.put(name, new Item(price, quantity));
            else existing.quantity += quantity;
        }

        void removeItem(String name) {
            if (items.remove(name) == null) {
                throw new IllegalStateException("item not found");
            }
        }

        int itemCount() {
            return items.values().stream().mapToInt(item -> item.quantity).sum();
        }

        double subtotal() {
            return Math.round(items.values().stream()
                .mapToDouble(item -> item.price * item.quantity).sum() * 100.0) / 100.0;
        }
    }

    interface Test { void run(); }

    static void check(boolean condition, String message) {
        if (!condition) throw new AssertionError(message);
    }

    static void expectIllegalArgument(Test action) {
        try { action.run(); }
        catch (IllegalArgumentException expected) { return; }
        throw new AssertionError("Expected IllegalArgumentException");
    }

    public static void main(String[] args) {
        Test[] tests = {
            () -> {
                ShoppingCart cart = new ShoppingCart();
                cart.addItem("Notebook", 50, 2);
                cart.addItem("Pen", 10, 3);
                check(cart.itemCount() == 5, "wrong item count");
                check(cart.subtotal() == 130, "wrong subtotal");
            },
            () -> {
                ShoppingCart cart = new ShoppingCart();
                cart.addItem("Notebook", 50, 2);
                cart.addItem("Notebook", 50, 1);
                check(cart.itemCount() == 3, "quantity not combined");
            },
            () -> {
                ShoppingCart cart = new ShoppingCart();
                cart.addItem("Notebook", 50, 2);
                cart.removeItem("Notebook");
                check(cart.itemCount() == 0, "cart should be empty");
            },
            () -> {
                ShoppingCart cart = new ShoppingCart();
                expectIllegalArgument(() -> cart.addItem("Pen", 10, 0));
                cart.addItem("Notebook", 50, 2);
                expectIllegalArgument(() -> cart.addItem("Notebook", 55, 1));
                check(cart.itemCount() == 2, "failed operation changed state");
            }
        };

        String[] names = {
            "add item and calculate subtotal",
            "combine repeated item",
            "remove item",
            "reject invalid writes"
        };
        int passed = 0, failed = 0;
        for (int i = 0; i < tests.length; i++) {
            try {
                tests[i].run();
                passed++;
                System.out.println("PASS: " + names[i]);
            } catch (Throwable error) {
                failed++;
                System.err.println("FAIL: " + names[i] + " - " + error);
            }
        }
        System.out.println("\nSummary: " + passed + " passed, " + failed + " failed");
        if (failed > 0) System.exit(1);
    }
}
