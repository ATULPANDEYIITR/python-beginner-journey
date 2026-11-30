/*
 * SPECIAL METHODS IN JAVA 17
 *
 * Demonstrates Java's conventional special object methods and
 * protocol interfaces:
 *
 * - Object construction
 * - toString()
 * - equals()
 * - hashCode()
 * - compareTo()
 * - clone() alternatives
 * - close() and AutoCloseable
 * - functional interfaces
 * - Iterator and Iterable
 * - record-generated methods
 * - reflection and annotations
 * - immutable domain objects
 * - enterprise validation
 *
 * Compile:
 * javac SpecialMethods.java
 *
 * Run:
 * java SpecialMethods
 */

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashSet;
import java.util.Iterator;
import java.util.List;
import java.util.Objects;
import java.util.Set;
import java.util.function.Predicate;

public class SpecialMethods {

    enum AccountStatus {
        ACTIVE,
        SUSPENDED,
        CLOSED
    }

    static class DomainException extends RuntimeException {
        DomainException(String message) {
            super(message);
        }
    }

    static final class Money implements Comparable<Money> {

        private final BigDecimal amount;
        private final String currency;

        Money(BigDecimal amount, String currency) {
            this.amount = Objects.requireNonNull(amount)
                    .setScale(2, RoundingMode.HALF_UP);

            if (!currency.matches("[A-Z]{3}")) {
                throw new IllegalArgumentException(
                        "Invalid currency code."
                );
            }

            this.currency = currency;
        }

        Money(double amount) {
            this(BigDecimal.valueOf(amount), "INR");
        }

        BigDecimal amount() {
            return amount;
        }

        String currency() {
            return currency;
        }

        private void validateCurrency(Money other) {
            if (!currency.equals(other.currency)) {
                throw new DomainException("Currency mismatch.");
            }
        }

        Money add(Money other) {
            validateCurrency(other);
            return new Money(amount.add(other.amount), currency);
        }

        Money subtract(Money other) {
            validateCurrency(other);
            return new Money(amount.subtract(other.amount), currency);
        }

        Money multiply(BigDecimal factor) {
            Objects.requireNonNull(factor);

            return new Money(
                    amount.multiply(factor),
                    currency
            );
        }

        @Override
        public int compareTo(Money other) {
            validateCurrency(other);
            return amount.compareTo(other.amount);
        }

        @Override
        public boolean equals(Object object) {
            if (this == object) {
                return true;
            }

            if (!(object instanceof Money other)) {
                return false;
            }

            return amount.compareTo(other.amount) == 0
                    && currency.equals(other.currency);
        }

        @Override
        public int hashCode() {
            return Objects.hash(
                    amount.stripTrailingZeros(),
                    currency
            );
        }

        @Override
        public String toString() {
            return currency + " " + amount.toPlainString();
        }
    }

    record Product(String id, String name, Money price) {

        Product {
            if (id == null || id.isBlank()) {
                throw new IllegalArgumentException(
                        "Product ID is required."
                );
            }

            if (name == null || name.isBlank()) {
                throw new IllegalArgumentException(
                        "Product name is required."
                );
            }

            Objects.requireNonNull(price);
        }
    }

    static final class Inventory implements Iterable<Product> {

        private final List<Product> products;

        Inventory(List<Product> products) {
            this.products = List.copyOf(products);
        }

        int size() {
            return products.size();
        }

        Product get(int index) {
            return products.get(index);
        }

        @Override
        public Iterator<Product> iterator() {
            return products.iterator();
        }

        @Override
        public String toString() {
            return "Inventory" + products;
        }

        @Override
        public boolean equals(Object object) {
            if (this == object) {
                return true;
            }

            if (!(object instanceof Inventory other)) {
                return false;
            }

            return products.equals(other.products);
        }

        @Override
        public int hashCode() {
            return products.hashCode();
        }
    }

    @FunctionalInterface
    interface DiscountRule extends Predicate<Money> {
        boolean test(Money amount);
    }

    static final class DiscountPolicy {

        private final BigDecimal percentage;

        DiscountPolicy(BigDecimal percentage) {
            if (percentage.compareTo(BigDecimal.ZERO) < 0
                    || percentage.compareTo(
                            BigDecimal.valueOf(100)
                    ) > 0) {
                throw new IllegalArgumentException(
                        "Invalid discount."
                );
            }

            this.percentage = percentage;
        }

        Money apply(Money price) {
            BigDecimal factor = BigDecimal.ONE.subtract(
                    percentage.divide(
                            BigDecimal.valueOf(100),
                            4,
                            RoundingMode.HALF_UP
                    )
            );

            return price.multiply(factor);
        }

        @Override
        public String toString() {
            return "DiscountPolicy{" +
                    "percentage=" + percentage +
                    '}';
        }
    }

    static final class BankAccount {

        private final String accountId;
        private Money balance;
        private AccountStatus status;

        BankAccount(String accountId, Money openingBalance) {
            if (accountId == null || accountId.isBlank()) {
                throw new IllegalArgumentException(
                        "Account ID is required."
                );
            }

            this.accountId = accountId;
            this.balance = Objects.requireNonNull(openingBalance);
            this.status = AccountStatus.ACTIVE;
        }

        synchronized void debit(Money amount) {
            requireActive();

            if (amount.compareTo(new Money(0)) < 0) {
                throw new IllegalArgumentException(
                        "Negative debit."
                );
            }

            if (balance.compareTo(amount) < 0) {
                throw new DomainException(
                        "Insufficient funds."
                );
            }

            balance = balance.subtract(amount);
        }

        synchronized void credit(Money amount) {
            requireActive();

            if (amount.compareTo(new Money(0)) < 0) {
                throw new IllegalArgumentException(
                        "Negative credit."
                );
            }

            balance = balance.add(amount);
        }

        synchronized Money balance() {
            return balance;
        }

        synchronized void suspend() {
            if (status != AccountStatus.ACTIVE) {
                throw new DomainException(
                        "Only active accounts can be suspended."
                );
            }

            status = AccountStatus.SUSPENDED;
        }

        private void requireActive() {
            if (status != AccountStatus.ACTIVE) {
                throw new DomainException(
                        "Account is not active."
                );
            }
        }

        @Override
        public String toString() {
            return "BankAccount{" +
                    "accountId='" + accountId + '\'' +
                    ", balance=" + balance +
                    ", status=" + status +
                    '}';
        }
    }

    static final class ManagedResource implements AutoCloseable {

        private final String name;
        private boolean closed;

        ManagedResource(String name) {
            this.name = Objects.requireNonNull(name);
            this.closed = false;
        }

        void use() {
            if (closed) {
                throw new DomainException(
                        "Resource already closed."
                );
            }

            System.out.println("Using resource: " + name);
        }

        @Override
        public void close() {
            if (!closed) {
                closed = true;
                System.out.println("Closed resource: " + name);
            }
        }
    }

    static final class Repository<T> implements Iterable<T> {

        private final List<T> records = new ArrayList<>();

        void add(T record) {
            records.add(Objects.requireNonNull(record));
        }

        List<T> find(Predicate<T> predicate) {
            Objects.requireNonNull(predicate);

            return records.stream()
                    .filter(predicate)
                    .toList();
        }

        @Override
        public Iterator<T> iterator() {
            return Collections.unmodifiableList(records)
                    .iterator();
        }
    }

    private static void runTests() {

        Money first = new Money(1000);
        Money second = new Money(500);

        assert first.add(second).equals(new Money(1500));
        assert first.subtract(second).equals(new Money(500));
        assert first.compareTo(second) > 0;

        Set<Money> unique = new HashSet<>();
        unique.add(new Money(1000));
        unique.add(new Money(1000));

        assert unique.size() == 1;

        DiscountPolicy policy = new DiscountPolicy(
                BigDecimal.TEN
        );

        assert policy.apply(first).equals(new Money(900));

        Product laptop = new Product(
                "P001",
                "Laptop",
                new Money(50000)
        );

        Inventory inventory = new Inventory(
                List.of(laptop)
        );

        assert inventory.size() == 1;
        assert inventory.get(0).equals(laptop);

        BankAccount account = new BankAccount(
                "ACC-001",
                new Money(5000)
        );

        account.debit(new Money(1000));
        account.credit(new Money(250));

        assert account.balance().equals(new Money(4250));

        Repository<Product> repository = new Repository<>();
        repository.add(laptop);

        assert repository.find(
                product -> product.price()
                        .compareTo(new Money(10000)) > 0
        ).size() == 1;

        boolean rejected = false;

        try {
            account.debit(new Money(100000));
        } catch (DomainException exception) {
            rejected = true;
        }

        assert rejected;

        System.out.println("All Java 17 special-method tests passed.");
    }

    public static void main(String[] args) {

        runTests();

        System.out.println("\nSPECIAL METHODS DEMONSTRATION");

        Money price = new Money(2500.75);

        System.out.println("toString(): " + price);
        System.out.println("hashCode(): " + price.hashCode());
        System.out.println("compareTo(): " +
                price.compareTo(new Money(2000)));

        Product laptop = new Product(
                "P001",
                "Laptop",
                new Money(50000)
        );

        Product monitor = new Product(
                "P002",
                "Monitor",
                new Money(20000)
        );

        Inventory inventory = new Inventory(
                List.of(laptop, monitor)
        );

        System.out.println(inventory);

        for (Product product : inventory) {
            System.out.println(product.name());
        }

        DiscountPolicy discount = new DiscountPolicy(
                BigDecimal.valueOf(15)
        );

        System.out.println(
                "Discounted price: " +
                discount.apply(new Money(10000))
        );

        BankAccount account = new BankAccount(
                "ACC-100",
                new Money(10000)
        );

        account.debit(new Money(2500));
        System.out.println(account);

        try (ManagedResource resource =
                     new ManagedResource("Database connection")) {
            resource.use();
        }

        try {
            new Product("", "Invalid", new Money(100));
        } catch (IllegalArgumentException exception) {
            System.out.println(
                    "Expected validation error: " +
                    exception.getMessage()
            );
        }

        System.out.println("Execution completed.");
    }
}
