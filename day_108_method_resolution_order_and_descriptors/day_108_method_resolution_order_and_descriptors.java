import java.util.List;

/**
 * Day 108: Method lookup, overriding, and descriptor-like properties.
 *
 * Java uses a defined superclass/interface model rather than Python's C3 MRO.
 * Accessor methods and validation provide a descriptor-like boundary for
 * controlling reads and writes to an object's fields.
 */
public class day_108_method_resolution_order_and_descriptors {
    interface Auditable {
        default String audit() {
            return "audit";
        }
    }

    interface Validatable {
        default String validate() {
            return "validation";
        }
    }

    static class WorkflowBase {
        List<String> execute() {
            return List.of("base execution");
        }
    }

    static class DataPipeline extends WorkflowBase
            implements Auditable, Validatable {

        @Override
        List<String> execute() {
            // Java resolves an overridden instance method through the
            // runtime class hierarchy. Interface default methods are
            // available explicitly through their interface contracts.
            return List.of("pipeline", audit(), validate(), super.execute().get(0));
        }
    }

    static final class Wallet {
        private final String owner;
        private double balance;

        Wallet(String owner, double initialBalance) {
            this.owner = owner;
            setBalance(initialBalance);
        }

        public String getOwner() {
            return owner;
        }

        public double getBalance() {
            return balance;
        }

        public void setBalance(double value) {
            if (!Double.isFinite(value) || value <= 0.0) {
                throw new IllegalArgumentException(
                    "balance must be a finite number greater than zero"
                );
            }
            balance = value;
        }
    }

    public static void main(String[] args) {
        DataPipeline pipeline = new DataPipeline();
        System.out.println("METHOD RESOLUTION AND INTERFACES");
        System.out.println(String.join(" -> ", pipeline.execute()));

        Wallet wallet = new Wallet("Asha", 2500.0);
        System.out.println("\nACCESSOR VALIDATION");
        System.out.println(wallet.getOwner() + "'s balance: " + wallet.getBalance());

        wallet.setBalance(3200.0);
        System.out.println("Updated balance: " + wallet.getBalance());

        try {
            wallet.setBalance(-5.0);
            throw new AssertionError("Negative value should have been rejected.");
        } catch (IllegalArgumentException expected) {
            System.out.println("Rejected invalid balance: " + expected.getMessage());
        }

        if (wallet.getBalance() != 3200.0) {
            throw new AssertionError("Wallet invariant was not preserved.");
        }
        System.out.println("All Day 108 demonstrations passed.");
    }
}
