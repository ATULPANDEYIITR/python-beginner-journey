#include <algorithm>
#include <chrono>
#include <functional>
#include <iostream>
#include <map>
#include <memory>
#include <stdexcept>
#include <string>
#include <unordered_set>
#include <utility>
#include <vector>

/*
 * Advanced Decorators in C++17
 *
 * Function-wrapper decorators and the object decorator pattern.
 * Includes authorization, validation, retry, timing, audit,
 * composition, and repository deployment governance.
 */

namespace advanced {

class DecoratorError : public std::runtime_error {
public:
    using std::runtime_error::runtime_error;
};

class AuthorizationError : public DecoratorError {
public:
    using DecoratorError::DecoratorError;
};

struct UserContext {
    std::string user_id;
    std::unordered_set<std::string> roles;
};

struct Deployment {
    std::string application;
    std::string version;
    std::string status;
};

using DeploymentFunction =
    std::function<Deployment(const UserContext&,
                             const std::string&,
                             const std::string&)>;

using Clock = std::chrono::steady_clock;

DeploymentFunction validate(DeploymentFunction next) {
    return [next = std::move(next)](
        const UserContext& user,
        const std::string& application,
        const std::string& version
    ) {
        if (user.user_id.empty()) {
            throw DecoratorError("User identity is required");
        }

        if (application.empty() || version.empty()) {
            throw DecoratorError("Invalid deployment parameters");
        }

        return next(user, application, version);
    };
}

DeploymentFunction authorize(
    DeploymentFunction next,
    std::string required_role
) {
    if (required_role.empty()) {
        throw DecoratorError("Required role cannot be empty");
    }

    return [next = std::move(next),
            required_role = std::move(required_role)](
        const UserContext& user,
        const std::string& application,
        const std::string& version
    ) {
        if (user.roles.find(required_role) == user.roles.end()) {
            throw AuthorizationError("Deployment permission denied");
        }

        return next(user, application, version);
    };
}

DeploymentFunction audit(DeploymentFunction next) {
    return [next = std::move(next)](
        const UserContext& user,
        const std::string& application,
        const std::string& version
    ) {
        std::cout << "[AUDIT] START user="
                  << user.user_id
                  << " application=" << application << '\n';

        try {
            Deployment result = next(user, application, version);

            std::cout << "[AUDIT] SUCCESS\n";
            return result;
        } catch (const std::exception& error) {
            std::cerr << "[AUDIT] FAILURE: "
                      << error.what() << '\n';
            throw;
        }
    };
}

DeploymentFunction timed(DeploymentFunction next) {
    return [next = std::move(next)](
        const UserContext& user,
        const std::string& application,
        const std::string& version
    ) {
        const auto start = Clock::now();

        try {
            Deployment result = next(user, application, version);

            const auto end = Clock::now();

            const auto elapsed =
                std::chrono::duration_cast<
                    std::chrono::microseconds
                >(end - start).count();

            std::cout << "[TIMING] " << elapsed << " microseconds\n";
            return result;
        } catch (...) {
            const auto end = Clock::now();

            const auto elapsed =
                std::chrono::duration_cast<
                    std::chrono::microseconds
                >(end - start).count();

            std::cerr << "[TIMING] Failed after "
                      << elapsed << " microseconds\n";
            throw;
        }
    };
}

DeploymentFunction retry(
    DeploymentFunction next,
    int attempts
) {
    if (attempts < 1 || attempts > 10) {
        throw DecoratorError("Invalid retry count");
    }

    return [next = std::move(next), attempts](
        const UserContext& user,
        const std::string& application,
        const std::string& version
    ) {
        for (int attempt = 1; attempt <= attempts; ++attempt) {
            try {
                return next(user, application, version);
            } catch (const std::runtime_error& error) {
                if (attempt == attempts) {
                    throw;
                }

                std::cerr << "[RETRY] Attempt "
                          << attempt
                          << " failed: "
                          << error.what() << '\n';
            }
        }

        throw DecoratorError("Retry execution failed");
    };
}

// Base object interface for structural decorators.
class DeploymentComponent {
public:
    virtual ~DeploymentComponent() = default;

    virtual Deployment execute(
        const UserContext& user,
        const std::string& application,
        const std::string& version
    ) = 0;
};

class BasicDeployment : public DeploymentComponent {
public:
    Deployment execute(
        const UserContext&,
        const std::string& application,
        const std::string& version
    ) override {
        return {
            application,
            version,
            "DEPLOYED"
        };
    }
};

class DeploymentDecorator : public DeploymentComponent {
protected:
    std::unique_ptr<DeploymentComponent> component_;

public:
    explicit DeploymentDecorator(
        std::unique_ptr<DeploymentComponent> component
    ) : component_(std::move(component)) {
        if (!component_) {
            throw DecoratorError("Component cannot be null");
        }
    }
};

class SecurityDecorator : public DeploymentDecorator {
public:
    using DeploymentDecorator::DeploymentDecorator;

    Deployment execute(
        const UserContext& user,
        const std::string& application,
        const std::string& version
    ) override {
        if (user.roles.count("release-manager") == 0) {
            throw AuthorizationError("Unauthorized deployment");
        }

        return component_->execute(
            user, application, version
        );
    }
};

class LoggingDecorator : public DeploymentDecorator {
public:
    using DeploymentDecorator::DeploymentDecorator;

    Deployment execute(
        const UserContext& user,
        const std::string& application,
        const std::string& version
    ) override {
        std::cout << "[OBJECT DECORATOR] Deploying "
                  << application << '\n';

        return component_->execute(
            user, application, version
        );
    }
};

} // namespace advanced

int main() {
    using namespace advanced;

    try {
        UserContext administrator{
            "employee-1001",
            {"developer", "release-manager"}
        };

        DeploymentFunction core =
            [](const UserContext&,
               const std::string& application,
               const std::string& version) {

                if (application == "unstable-service") {
                    throw std::runtime_error(
                        "Deployment infrastructure unavailable"
                    );
                }

                return Deployment{
                    application,
                    version,
                    "DEPLOYED"
                };
            };

        // The outermost decorator executes first.
        DeploymentFunction pipeline =
            timed(
                audit(
                    authorize(
                        validate(
                            retry(core, 2)
                        ),
                        "release-manager"
                    )
                )
            );

        Deployment result = pipeline(
            administrator,
            "payment-api",
            "2.4.0"
        );

        std::cout << "Deployment status: "
                  << result.status << '\n';

        // Demonstrate rejection by authorization.
        try {
            UserContext developer{
                "employee-1002",
                {"developer"}
            };

            pipeline(
                developer,
                "inventory-api",
                "1.0.0"
            );
        } catch (const AuthorizationError& error) {
            std::cout << "Security rejection: "
                      << error.what() << '\n';
        }

        // Demonstrate input validation.
        try {
            pipeline(
                administrator,
                "",
                "1.0.0"
            );
        } catch (const DecoratorError& error) {
            std::cout << "Validation rejection: "
                      << error.what() << '\n';
        }

        // Demonstrate object-oriented decorators.
        std::unique_ptr<DeploymentComponent> component =
            std::make_unique<LoggingDecorator>(
                std::make_unique<SecurityDecorator>(
                    std::make_unique<BasicDeployment>()
                )
            );

        Deployment object_result = component->execute(
            administrator,
            "analytics-api",
            "5.0.0"
        );

        std::cout << "Object decorator result: "
                  << object_result.status << '\n';

        // Demonstrate decorator construction validation.
        try {
            retry(core, 0);
        } catch (const DecoratorError& error) {
            std::cout << "Configuration rejection: "
                      << error.what() << '\n';
        }

        std::cout << "C++17 demonstrations completed.\n";

    } catch (const std::exception& error) {
        std::cerr << "Fatal error: "
                  << error.what() << '\n';

        return 1;
    }

    return 0;
}
