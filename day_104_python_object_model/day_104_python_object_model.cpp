#include <algorithm>
#include <cmath>
#include <cstdint>
#include <iostream>
#include <memory>
#include <stdexcept>
#include <string>
#include <typeinfo>
#include <unordered_set>
#include <utility>
#include <vector>

/*
 * C++17 Object Model Demonstration
 *
 * Demonstrates:
 * - Classes and objects
 * - Constructors and destructors
 * - Encapsulation
 * - Inheritance and polymorphism
 * - Virtual functions
 * - Operator overloading
 * - Copy and move semantics
 * - Static members
 * - RTTI
 * - Smart pointers
 */

class ValidationError : public std::invalid_argument {
public:
    explicit ValidationError(const std::string& message)
        : std::invalid_argument(message) {}
};

class Entity {
protected:
    std::string name_;

public:
    static inline std::size_t instance_count = 0;

    explicit Entity(std::string name)
        : name_(std::move(name)) {
        if (name_.empty()) {
            throw ValidationError("Name cannot be empty.");
        }
        ++instance_count;
    }

    Entity(const Entity& other)
        : name_(other.name_) {
        ++instance_count;
    }

    Entity(Entity&& other) noexcept
        : name_(std::move(other.name_)) {
        ++instance_count;
    }

    Entity& operator=(const Entity& other) {
        if (this != &other) {
            name_ = other.name_;
        }
        return *this;
    }

    Entity& operator=(Entity&& other) noexcept {
        if (this != &other) {
            name_ = std::move(other.name_);
        }
        return *this;
    }

    virtual ~Entity() {
        --instance_count;
    }

    const std::string& name() const noexcept {
        return name_;
    }

    virtual std::string describe() const {
        return "entity: " + name_;
    }

    virtual std::unique_ptr<Entity> clone() const {
        return std::make_unique<Entity>(*this);
    }

    bool operator==(const Entity& other) const noexcept {
        return typeid(*this) == typeid(other) &&
               name_ == other.name_;
    }
};

class Product : public Entity {
private:
    double price_;

public:
    explicit Product(std::string name, double price)
        : Entity(std::move(name)), price_(price) {
        validatePrice(price_);
    }

    Product(const Product& other)
        : Entity(other), price_(other.price_) {}

    Product(Product&& other) noexcept
        : Entity(std::move(other)), price_(other.price_) {}

    Product& operator=(const Product& other) {
        if (this != &other) {
            Entity::operator=(other);
            price_ = other.price_;
        }
        return *this;
    }

    Product& operator=(Product&& other) noexcept {
        if (this != &other) {
            Entity::operator=(std::move(other));
            price_ = other.price_;
        }
        return *this;
    }

    static void validatePrice(double price) {
        if (!std::isfinite(price) || price <= 0) {
            throw ValidationError(
                "Price must be a positive finite number."
            );
        }
    }

    double price() const noexcept {
        return price_;
    }

    void setPrice(double price) {
        validatePrice(price);
        price_ = price;
    }

    std::string describe() const override {
        return "product: " + name_ +
               ", price=" + std::to_string(price_);
    }

    std::unique_ptr<Entity> clone() const override {
        return std::make_unique<Product>(*this);
    }

    double operator+(const Product& other) const noexcept {
        return price_ + other.price_;
    }

    bool operator<(const Product& other) const noexcept {
        return price_ < other.price_;
    }
};

class DiscountedProduct final : public Product {
private:
    double discount_;

public:
    DiscountedProduct(
        std::string name,
        double price,
        double discount
    )
        : Product(std::move(name), price), discount_(discount) {
        if (!std::isfinite(discount_) ||
            discount_ < 0 ||
            discount_ > 100) {
            throw ValidationError("Invalid discount percentage.");
        }
    }

    double finalPrice() const noexcept {
        return price() * (1.0 - discount_ / 100.0);
    }

    std::string describe() const override {
        return Product::describe() +
               ", discount=" + std::to_string(discount_) +
               "%, final=" + std::to_string(finalPrice());
    }
};

void demonstrateObjectModel() {
    std::cout << "C++17 OBJECT MODEL\n";
    std::cout << std::string(55, '=') << '\n';

    Product laptop("Laptop", 75000);
    Product phone("Phone", 30000);

    std::cout << "\n1. Classes and objects\n";
    std::cout << laptop.describe() << '\n';

    std::cout << "\n2. Encapsulation\n";
    std::cout << "Price: " << laptop.price() << '\n';

    try {
        laptop.setPrice(-100);
    } catch (const ValidationError& error) {
        std::cout << "Validation: " << error.what() << '\n';
    }

    std::cout << "\n3. Operator overloading\n";
    std::cout << "Combined price: " << laptop + phone << '\n';
    std::cout << "Phone cheaper: " << (phone < laptop) << '\n';

    std::cout << "\n4. Inheritance\n";
    DiscountedProduct monitor("Monitor", 20000, 10);
    std::cout << monitor.describe() << '\n';

    std::cout << "\n5. Polymorphism\n";
    std::vector<std::unique_ptr<Entity>> objects;

    objects.push_back(std::make_unique<Product>("Keyboard", 3000));
    objects.push_back(
        std::make_unique<DiscountedProduct>("Mouse", 1500, 20)
    );

    for (const auto& object : objects) {
        std::cout << object->describe() << '\n';
    }

    std::cout << "\n6. Copy semantics\n";
    Product copied = laptop;
    std::cout << "Copied object: " << copied.describe() << '\n';

    std::cout << "\n7. Move semantics\n";
    Product moved = std::move(copied);
    std::cout << "Moved object: " << moved.describe() << '\n';

    std::cout << "\n8. RTTI\n";
    Entity* base = &monitor;
    std::cout << "Dynamic type: " << typeid(*base).name() << '\n';

    if (auto* derived = dynamic_cast<DiscountedProduct*>(base)) {
        std::cout << "Discounted final price: "
                  << derived->finalPrice() << '\n';
    }

    std::cout << "\n9. Virtual cloning\n";
    std::unique_ptr<Entity> cloned = laptop.clone();
    std::cout << cloned->describe() << '\n';

    std::cout << "\n10. Static members\n";
    std::cout << "Live Entity instances: "
              << Entity::instance_count << '\n';
}

int main() {
    try {
        demonstrateObjectModel();
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "Execution failed: " << error.what() << '\n';
        return 1;
    }
}
