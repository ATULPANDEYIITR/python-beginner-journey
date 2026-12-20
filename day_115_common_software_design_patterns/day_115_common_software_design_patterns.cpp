// Day 115: Strategy, Factory, Observer, and Adapter patterns in C++17.
// Compile: g++ -std=c++17 -Wall -Wextra -pedantic file.cpp -o day115
//
// Interfaces keep strategies interchangeable. The observer stores callbacks,
// while the adapter gives a legacy class the interface expected by new code.

#include <functional>
#include <iostream>
#include <map>
#include <memory>
#include <stdexcept>
#include <string>
#include <vector>

class DiscountStrategy {
public:
    virtual ~DiscountStrategy() = default;
    virtual double discount(double amount) const = 0;
};

class NoDiscount final : public DiscountStrategy {
public:
    double discount(double) const override { return 0.0; }
};
class MemberDiscount final : public DiscountStrategy {
public:
    double discount(double amount) const override { return amount * 0.10; }
};
class SeasonalDiscount final : public DiscountStrategy {
public:
    double discount(double amount) const override { return amount * 0.15; }
};

std::unique_ptr<DiscountStrategy> createDiscount(const std::string& name) {
    if (name == "none") return std::make_unique<NoDiscount>();
    if (name == "member") return std::make_unique<MemberDiscount>();
    if (name == "seasonal") return std::make_unique<SeasonalDiscount>();
    throw std::invalid_argument("unknown discount strategy");
}

class EventBus {
    std::map<std::string, std::vector<std::function<void(const std::string&)>>> listeners_;
public:
    void subscribe(const std::string& event,
                   std::function<void(const std::string&)> callback) {
        listeners_[event].push_back(std::move(callback));
    }
    void publish(const std::string& event, const std::string& payload) const {
        auto found = listeners_.find(event);
        if (found == listeners_.end()) return;
        for (const auto& callback : found->second) callback(payload);
    }
};

class LegacyNotifier {
public:
    void sendSms(const std::string& phone, const std::string& message) const {
        std::cout << "LEGACY SMS to " << phone << ": " << message << '\n';
    }
};
class NotificationAdapter {
    const LegacyNotifier& legacy_;
public:
    explicit NotificationAdapter(const LegacyNotifier& legacy) : legacy_(legacy) {}
    void send(const std::string& recipient, const std::string& message) const {
        legacy_.sendSms(recipient, message);
    }
};

int main() {
    try {
        auto strategy = createDiscount("member");
        const double total = 1000.0 - strategy->discount(1000.0);
        if (total != 900.0) throw std::runtime_error("incorrect invoice total");
        std::cout << "STRATEGY + FACTORY: invoice total = " << total << '\n';

        EventBus bus;
        std::vector<std::string> received;
        bus.subscribe("invoice.paid", [&](const std::string& id) {
            received.push_back("email:" + id);
        });
        bus.subscribe("invoice.paid", [&](const std::string& id) {
            received.push_back("audit:" + id);
        });
        bus.publish("invoice.paid", "INV-001");
        if (received.size() != 2) throw std::runtime_error("observer delivery failed");
        std::cout << "OBSERVER: " << received[0] << ", " << received[1] << '\n';

        LegacyNotifier legacy;
        NotificationAdapter adapter(legacy);
        adapter.send("+910000000000", "Invoice INV-001 paid");
        std::cout << "All Day 115 demonstrations passed.\n";
    } catch (const std::exception& error) {
        std::cerr << "Error: " << error.what() << '\n';
        return 1;
    }
    return 0;
}
