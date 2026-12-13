#!/usr/bin/env python3
"""
Python Object Model Demonstration

Demonstrates:
- Classes and instances
- Object identity and equality
- Attributes and namespaces
- Instance, class, and static methods
- Inheritance and method resolution order
- Encapsulation and properties
- Special methods
- Operator overloading
- Dynamic attribute access
- Descriptor protocol
- Metaclasses
"""

from __future__ import annotations

from typing import Any, ClassVar


class ValidationError(ValueError):
    """Raised when an object receives invalid data."""


class PositiveValue:
    """Descriptor enforcing positive numeric values."""

    def __init__(self) -> None:
        self.storage_name = ""

    def __set_name__(self, owner: type, name: str) -> None:
        self.storage_name = f"_{name}"

    def __get__(self, instance: object, owner: type | None = None) -> Any:
        if instance is None:
            return self
        return getattr(instance, self.storage_name)

    def __set__(self, instance: object, value: float) -> None:
        if isinstance(value, bool) or not isinstance(value, (int, float)):
            raise ValidationError("Value must be numeric.")
        if value <= 0:
            raise ValidationError("Value must be positive.")
        setattr(instance, self.storage_name, float(value))


class ObjectRegistry:
    """Tracks instances created from registered classes."""

    instances: ClassVar[list[object]] = []

    def __init__(self) -> None:
        self.instances.append(self)


class Entity(ObjectRegistry):
    category = "entity"

    def __init__(self, name: str) -> None:
        super().__init__()
        if not isinstance(name, str) or not name.strip():
            raise ValidationError("Name must be a non-empty string.")
        self.name = name.strip()

    def describe(self) -> str:
        return f"{self.category}: {self.name}"

    def __str__(self) -> str:
        return self.describe()

    def __repr__(self) -> str:
        return f"{type(self).__name__}(name={self.name!r})"

    def __eq__(self, other: object) -> bool:
        return (
            type(self) is type(other)
            and self.name == other.name
        )

    def __hash__(self) -> int:
        return hash((type(self), self.name))


class Product(Entity):
    category = "product"
    price = PositiveValue()

    def __init__(self, name: str, price: float) -> None:
        super().__init__(name)
        self.price = price

    def describe(self) -> str:
        return f"{super().describe()}, price={self.price:.2f}"

    def __add__(self, other: object) -> float:
        if not isinstance(other, Product):
            return NotImplemented
        return self.price + other.price

    def __lt__(self, other: object) -> bool:
        if not isinstance(other, Product):
            return NotImplemented
        return self.price < other.price

    @classmethod
    def from_dictionary(cls, data: dict[str, Any]) -> Product:
        if not isinstance(data, dict):
            raise ValidationError("Expected a dictionary.")
        if set(data) != {"name", "price"}:
            raise ValidationError("Dictionary must contain name and price.")
        return cls(data["name"], data["price"])

    @staticmethod
    def currency() -> str:
        return "INR"


class DiscountedProduct(Product):
    category = "discounted_product"

    def __init__(
        self,
        name: str,
        price: float,
        discount_percent: float
    ) -> None:
        super().__init__(name, price)

        if isinstance(discount_percent, bool):
            raise ValidationError("Discount must be numeric.")

        if not isinstance(discount_percent, (int, float)):
            raise ValidationError("Discount must be numeric.")

        if not 0 <= discount_percent <= 100:
            raise ValidationError("Discount must be between 0 and 100.")

        self.discount_percent = float(discount_percent)

    @property
    def final_price(self) -> float:
        return self.price * (1 - self.discount_percent / 100)

    def describe(self) -> str:
        return (
            f"{super().describe()}, "
            f"discount={self.discount_percent:.2f}%, "
            f"final_price={self.final_price:.2f}"
        )


class ProductMeta(type):
    """Metaclass that validates class definitions."""

    def __new__(
        mcs,
        name: str,
        bases: tuple[type, ...],
        namespace: dict[str, Any]
    ) -> type:
        if not isinstance(name, str) or not name:
            raise TypeError("Class name must be non-empty.")
        return super().__new__(mcs, name, bases, namespace)


class AuditedProduct(metaclass=ProductMeta):
    """Example class created through a custom metaclass."""

    def __init__(self, name: str) -> None:
        if not isinstance(name, str) or not name.strip():
            raise ValidationError("Invalid product name.")
        self.name = name.strip()


def demonstrate_object_model() -> None:
    print("PYTHON OBJECT MODEL")
    print("=" * 55)

    # Class and instance namespaces.
    first = Product("Laptop", 75000)
    second = Product("Phone", 30000)

    print("\n1. Classes and instances")
    print("Class:", Product)
    print("Instance:", first)
    print("Instance dictionary:", first.__dict__)
    print("Class dictionary contains price:", "price" in Product.__dict__)

    # Identity and equality.
    duplicate = Product("Laptop", 75000)

    print("\n2. Identity and equality")
    print("first is duplicate:", first is duplicate)
    print("first == duplicate:", first == duplicate)
    print("Identity:", id(first))
    print("Hash:", hash(first))

    # Inheritance and MRO.
    discounted = DiscountedProduct("Monitor", 20000, 10)

    print("\n3. Inheritance and MRO")
    print("MRO:", [cls.__name__ for cls in DiscountedProduct.__mro__])
    print("Description:", discounted.describe())
    print("Final price:", discounted.final_price)

    # Descriptor protocol.
    print("\n4. Descriptor protocol")
    print("Price descriptor:", first.price)

    try:
        first.price = -500
    except ValidationError as error:
        print("Validation:", error)

    # Methods.
    print("\n5. Methods")
    print("Class method:", Product.from_dictionary(
        {"name": "Tablet", "price": 25000}
    ))
    print("Static method:", Product.currency())

    # Special methods and operator overloading.
    print("\n6. Special methods")
    print("Combined prices:", first + second)
    print("Price comparison:", second < first)
    print("Representation:", repr(first))

    # Dynamic attributes.
    print("\n7. Dynamic attributes")
    first.color = "Black"
    print("Dynamic attribute:", first.color)
    print("Has attribute:", hasattr(first, "color"))
    del first.color
    print("After deletion:", hasattr(first, "color"))

    # Object registry.
    print("\n8. Object registry")
    print("Registered instances:", len(ObjectRegistry.instances))

    # Metaclass.
    print("\n9. Metaclass")
    audited = AuditedProduct("Security Token")
    print("Created object:", audited.name)
    print("Metaclass:", type(AuditedProduct))

    # Reflection.
    print("\n10. Introspection")
    print("Object type:", type(first).__name__)
    print("Is Product:", isinstance(first, Product))
    print("Is Entity:", isinstance(first, Entity))
    print("Attributes:", sorted(vars(first)))


def main() -> None:
    try:
        demonstrate_object_model()
    except (ValidationError, TypeError, AttributeError) as error:
        raise SystemExit(f"Execution failed: {error}") from error


if __name__ == "__main__":
    main()
