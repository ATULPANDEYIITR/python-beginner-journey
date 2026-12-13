import java.util.ArrayList;
import java.util.List;
import java.util.Objects;

/*
 * Java 17 Object Model Demonstration
 *
 * Demonstrates:
 * - Classes and objects
 * - Constructors
 * - Encapsulation
 * - Inheritance
 * - Polymorphism
 * - Method overriding and overloading
 * - Object identity and equality
 * - Static and final members
 * - Reflection
 * - Interfaces
 */

public class Main {

    static class ValidationException extends IllegalArgumentException {
        public ValidationException(String message) {
            super(message);
        }
    }

    interface Describable {
        String describe();
    }

    static abstract class Entity implements Describable {
        private static int instanceCount = 0;

        private final String name;

        protected Entity(String name) {
            if (name == null || name.isBlank()) {
                throw new ValidationException(
                    "Name must be a non-empty string."
                );
            }

            this.name = name.trim();
            instanceCount++;
        }

        public final String getName() {
            return name;
        }

        public static int getInstanceCount() {
            return instanceCount;
        }

        @Override
        public boolean equals(Object object) {
            if (this == object) {
                return true;
            }

            if (object == null || getClass() != object.getClass()) {
                return false;
            }

            Entity entity = (Entity) object;
            return name.equals(entity.name);
        }

        @Override
        public int hashCode() {
            return Objects.hash(getClass(), name);
        }

        @Override
        public String toString() {
            return describe();
        }
    }

    static class Product extends Entity {
        private double price;

        public Product(String name, double price) {
            super(name);
            setPrice(price);
        }

        public double getPrice() {
            return price;
        }

        public final void setPrice(double price) {
            if (!Double.isFinite(price) || price <= 0) {
                throw new ValidationException(
                    "Price must be a positive finite number."
                );
            }

            this.price = price;
        }

        @Override
        public String describe() {
            return "product: " + getName() +
                   ", price=" + String.format("%.2f", price);
        }

        public double addPrice(Product other) {
            Objects.requireNonNull(other, "Product cannot be null.");
            return price + other.price;
        }

        public static Product fromValues(String name, double price) {
            return new Product(name, price);
        }
    }

    static final class DiscountedProduct extends Product {
        private final double discountPercent;

        public DiscountedProduct(
            String name,
            double price,
            double discountPercent
        ) {
            super(name, price);

            if (!Double.isFinite(discountPercent) ||
                discountPercent < 0 ||
                discountPercent > 100) {
                throw new ValidationException(
                    "Discount must be between 0 and 100."
                );
            }

            this.discountPercent = discountPercent;
        }

        public double getFinalPrice() {
            return getPrice() * (1 - discountPercent / 100);
        }

        @Override
        public String describe() {
            return super.describe() +
                   ", discount=" + discountPercent +
                   "%, final=" + getFinalPrice();
        }
    }

    static void demonstrateObjectModel() throws ReflectiveOperationException {
        System.out.println("JAVA 17 OBJECT MODEL");
        System.out.println("=".repeat(55));

        Product laptop = new Product("Laptop", 75000);
        Product phone = new Product("Phone", 30000);
        Product duplicate = new Product("Laptop", 75000);

        System.out.println("\n1. Classes and objects");
        System.out.println("Object: " + laptop);
        System.out.println("Class: " + laptop.getClass().getName());

        System.out.println("\n2. Identity and equality");
        System.out.println("Same reference: " + (laptop == duplicate));
        System.out.println("Logical equality: " + laptop.equals(duplicate));
        System.out.println("Hash code: " + laptop.hashCode());

        System.out.println("\n3. Encapsulation");
        System.out.println("Price: " + laptop.getPrice());

        try {
            laptop.setPrice(-500);
        } catch (ValidationException error) {
            System.out.println("Validation: " + error.getMessage());
        }

        System.out.println("\n4. Inheritance and polymorphism");
        DiscountedProduct monitor =
            new DiscountedProduct("Monitor", 20000, 10);

        Entity entity = monitor;
        System.out.println(entity.describe());
        System.out.println("Final price: " + monitor.getFinalPrice());

        System.out.println("\n5. Method overloading");
        System.out.println(
            "Combined price: " + laptop.addPrice(phone)
        );

        System.out.println("\n6. Static methods");
        Product tablet = Product.fromValues("Tablet", 25000);
        System.out.println(tablet.describe());

        System.out.println("\n7. Interface implementation");
        List<Describable> items = new ArrayList<>();
        items.add(laptop);
        items.add(phone);
        items.add(monitor);

        for (Describable item : items) {
            System.out.println(item.describe());
        }

        System.out.println("\n8. Reflection");
        Class<?> type = laptop.getClass();

        System.out.println("Class name: " + type.getName());
        System.out.println("Superclass: " +
            type.getSuperclass().getSimpleName());

        System.out.println("Declared fields:");
        for (var field : type.getDeclaredFields()) {
            System.out.println(
                field.getName() + ": " + field.getType().getSimpleName()
            );
        }

        System.out.println("\n9. Runtime type checks");
        System.out.println(
            "Is Product: " + (laptop instanceof Product)
        );
        System.out.println(
            "Is Entity: " + (laptop instanceof Entity)
        );

        System.out.println("\n10. Static instance tracking");
        System.out.println(
            "Created Entity instances: " + Entity.getInstanceCount()
        );
    }

    public static void main(String[] args) {
        try {
            demonstrateObjectModel();
        } catch (ReflectiveOperationException | RuntimeException error) {
            System.err.println(
                "Execution failed: " + error.getMessage()
            );
            System.exitCode = 1;
        }
    }
}
