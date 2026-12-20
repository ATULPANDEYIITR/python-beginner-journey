import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.function.Consumer;

/**
 * Day 115: Common design patterns in Java 17.
 *
 * Strategy selects an interchangeable algorithm. Factory centralises creation.
 * Observer broadcasts events to subscribers. Adapter converts an old API into
 * the interface expected by new application code.
 */
class Day115CommonSoftwareDesignPatterns {
    interface DiscountStrategy {
        double discount(double amount);
    }
    static final class NoDiscount implements DiscountStrategy {
        public double discount(double amount) { return 0.0; }
    }
    static final class MemberDiscount implements DiscountStrategy {
        public double discount(double amount) { return amount * 0.10; }
    }
    static final class SeasonalDiscount implements DiscountStrategy {
        public double discount(double amount) { return amount * 0.15; }
    }

    static DiscountStrategy createDiscount(String name) {
        return switch (name.toLowerCase()) {
            case "none" -> new NoDiscount();
            case "member" -> new MemberDiscount();
            case "seasonal" -> new SeasonalDiscount();
            default -> throw new IllegalArgumentException("unknown discount strategy");
        };
    }

    static final class EventBus {
        private final Map<String, List<Consumer<String>>> listeners = new HashMap<>();
        void subscribe(String event, Consumer<String> listener) {
            listeners.computeIfAbsent(event, ignored -> new ArrayList<>()).add(listener);
        }
        void publish(String event, String payload) {
            for (Consumer<String> listener :
                    listeners.getOrDefault(event, List.of())) {
                listener.accept(payload);
            }
        }
    }

    static final class LegacyNotifier {
        void sendSms(String phone, String message) {
            System.out.println("LEGACY SMS to " + phone + ": " + message);
        }
    }
    interface Notifier {
        void send(String recipient, String message);
    }
    static final class NotificationAdapter implements Notifier {
        private final LegacyNotifier legacy;
        NotificationAdapter(LegacyNotifier legacy) { this.legacy = legacy; }
        public void send(String recipient, String message) {
            legacy.sendSms(recipient, message);
        }
    }

    public static void main(String[] args) {
        DiscountStrategy strategy = createDiscount("member");
        double total = 1000.0 - strategy.discount(1000.0);
        if (total != 900.0) throw new AssertionError("incorrect invoice total");
        System.out.println("STRATEGY + FACTORY: invoice total = " + total);

        EventBus bus = new EventBus();
        List<String> received = new ArrayList<>();
        bus.subscribe("invoice.paid", id -> received.add("email:" + id));
        bus.subscribe("invoice.paid", id -> received.add("audit:" + id));
        bus.publish("invoice.paid", "INV-001");
        if (received.size() != 2) throw new AssertionError("observer delivery failed");
        System.out.println("OBSERVER: " + String.join(", ", received));

        Notifier notifier = new NotificationAdapter(new LegacyNotifier());
        notifier.send("+910000000000", "Invoice INV-001 paid");
        System.out.println("All Day 115 demonstrations passed.");
    }
}
