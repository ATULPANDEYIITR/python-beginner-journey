// Day 116: HTTP API design and client boundaries in C++17.
// Compile: g++ -std=c++17 -Wall -Wextra -pedantic file.cpp -o day116
//
// The C++17 standard library has no HTTP client or JSON parser. This runnable
// example models a transport boundary with an injected fake. A real application
// can implement HttpTransport using libcurl or Boost.Beast and a JSON library.

#include <iostream>
#include <map>
#include <stdexcept>
#include <string>

struct HttpResponse {
    int status;
    std::string body;
    std::string contentType;
};

class HttpTransport {
public:
    virtual ~HttpTransport() = default;
    virtual HttpResponse get(const std::string& path, int timeoutSeconds) = 0;
};

class FakeApiTransport final : public HttpTransport {
public:
    HttpResponse get(const std::string& path, int timeoutSeconds) override {
        if (timeoutSeconds <= 0) throw std::invalid_argument("timeout must be positive");
        if (path == "/health") return {200, "{\"status\":\"ok\"}", "application/json"};
        if (path == "/items/7") return {200, "{\"id\":7,\"name\":\"Notebook\"}", "application/json"};
        return {404, "{\"error\":\"not found\"}", "application/json"};
    }
};

class ApiClient {
    HttpTransport& transport_;
public:
    explicit ApiClient(HttpTransport& transport) : transport_(transport) {}

    HttpResponse get(const std::string& path) {
        const HttpResponse response = transport_.get(path, 3);
        if (response.status < 200 || response.status >= 300) {
            throw std::runtime_error("API returned HTTP " +
                                     std::to_string(response.status));
        }
        if (response.contentType.find("application/json") != 0) {
            throw std::runtime_error("API returned an unexpected content type");
        }
        return response;
    }
};

int main() {
    try {
        FakeApiTransport transport;
        ApiClient client(transport);

        const auto health = client.get("/health");
        const auto item = client.get("/items/7");

        std::cout << "GET /health: HTTP " << health.status
                  << " " << health.body << '\n';
        std::cout << "GET /items/7: HTTP " << item.status
                  << " " << item.body << '\n';

        try {
            (void)client.get("/missing");
        } catch (const std::runtime_error& error) {
            std::cout << "Expected API error: " << error.what() << '\n';
        }

        std::cout << "All Day 116 API contract checks passed.\n";
    } catch (const std::exception& error) {
        std::cerr << "API demonstration failed: " << error.what() << '\n';
        return 1;
    }
    return 0;
}
