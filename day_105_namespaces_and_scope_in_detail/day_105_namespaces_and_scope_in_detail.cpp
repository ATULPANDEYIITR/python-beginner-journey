#include <algorithm>
#include <iostream>
#include <map>
#include <memory>
#include <regex>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

/*
 * Namespaces and Scope in Detail
 * C++17 implementation of a lexical scope manager.
 *
 * Features:
 * - Multiple independent namespaces.
 * - Nested lexical scopes.
 * - Variable declaration and shadowing.
 * - Nearest-scope variable resolution.
 * - Assignment to existing declarations.
 * - Qualified namespace lookup.
 * - Visible-variable inspection.
 */

class ScopeError : public std::runtime_error {
public:
    explicit ScopeError(const std::string& message)
        : std::runtime_error(message) {}
};

class Scope {
public:
    int id;
    Scope* parent;
    std::map<std::string, std::string> variables;

    Scope(int scopeId, Scope* parentScope = nullptr)
        : id(scopeId), parent(parentScope) {}

    Scope* resolve(const std::string& name) {
        Scope* current = this;

        while (current != nullptr) {
            if (current->variables.find(name) !=
                current->variables.end()) {
                return current;
            }

            current = current->parent;
        }

        return nullptr;
    }
};

class Namespace {
public:
    std::string name;
    std::vector<std::unique_ptr<Scope>> scopes;
    Scope* root;
    Scope* current;

    Namespace(const std::string& namespaceName, int rootId)
        : name(namespaceName) {
        scopes.push_back(std::make_unique<Scope>(rootId));
        root = scopes.back().get();
        current = root;
    }

    void enter(int id) {
        scopes.push_back(
            std::make_unique<Scope>(id, current)
        );

        current = scopes.back().get();
    }

    void exit() {
        if (current->parent == nullptr) {
            throw ScopeError("Cannot exit the root scope.");
        }

        current = current->parent;
    }

    void declare(const std::string& name,
                 const std::string& value) {
        if (current->variables.count(name)) {
            throw ScopeError(
                "Variable '" + name +
                "' already declared in this scope."
            );
        }

        current->variables[name] = value;
    }

    void assign(const std::string& name,
                const std::string& value) {
        Scope* target = current->resolve(name);

        if (target == nullptr) {
            throw ScopeError(
                "Variable '" + name + "' is not declared."
            );
        }

        target->variables[name] = value;
    }

    std::string lookup(const std::string& name) const {
        Scope* target = current->resolve(name);

        if (target == nullptr) {
            throw ScopeError(
                "Variable '" + name + "' not found."
            );
        }

        return target->variables.at(name);
    }

    std::map<std::string, std::string> visibleVariables() const {
        std::map<std::string, std::string> result;
        const Scope* scope = current;

        while (scope != nullptr) {
            for (const auto& entry : scope->variables) {
                result.emplace(entry.first, entry.second);
            }

            scope = scope->parent;
        }

        return result;
    }
};

class ScopeManager {
private:
    std::map<std::string, std::unique_ptr<Namespace>> namespaces;
    std::string activeNamespace;
    bool hasActiveNamespace = false;
    int nextScopeId = 1;

    static void validateIdentifier(const std::string& name) {
        static const std::regex pattern(
            R"(^[A-Za-z_][A-Za-z0-9_]*$)"
        );

        if (!std::regex_match(name, pattern)) {
            throw ScopeError("Invalid identifier: '" + name + "'.");
        }
    }

public:
    void createNamespace(const std::string& name) {
        validateIdentifier(name);

        if (namespaces.find(name) == namespaces.end()) {
            namespaces[name] = std::make_unique<Namespace>(
                name, nextScopeId++
            );
        }

        activeNamespace = name;
        hasActiveNamespace = true;
    }

    Namespace& active() {
        if (!hasActiveNamespace) {
            throw ScopeError(
                "Create or select a namespace first."
            );
        }

        return *namespaces.at(activeNamespace);
    }

    void enterScope() {
        active().enter(nextScopeId++);
    }

    void exitScope() {
        active().exit();
    }

    void declare(const std::string& name,
                 const std::string& value) {
        validateIdentifier(name);
        active().declare(name, value);
    }

    void assign(const std::string& name,
                const std::string& value) {
        validateIdentifier(name);
        active().assign(name, value);
    }

    std::string lookup(const std::string& reference) {
        const std::size_t separator = reference.find("::");

        if (separator != std::string::npos) {
            if (reference.find("::", separator + 2) !=
                std::string::npos) {
                throw ScopeError(
                    "Invalid qualified variable reference."
                );
            }

            const std::string namespaceName =
                reference.substr(0, separator);

            const std::string variableName =
                reference.substr(separator + 2);

            validateIdentifier(namespaceName);
            validateIdentifier(variableName);

            auto iterator = namespaces.find(namespaceName);

            if (iterator == namespaces.end()) {
                throw ScopeError(
                    "Namespace '" + namespaceName +
                    "' does not exist."
                );
            }

            Scope* target =
                iterator->second->root->resolve(variableName);

            if (target == nullptr) {
                throw ScopeError(
                    "Variable '" + reference + "' not found."
                );
            }

            return target->variables.at(variableName);
        }

        validateIdentifier(reference);
        return active().lookup(reference);
    }

    void show() {
        Namespace& ns = active();

        std::cout << "Namespace: " << ns.name
                  << " | Scope ID: " << ns.current->id
                  << '\n';

        const auto variables = ns.visibleVariables();

        if (variables.empty()) {
            std::cout << "(No visible variables)\n";
            return;
        }

        for (const auto& entry : variables) {
            std::cout << entry.first << " = "
                      << entry.second << '\n';
        }
    }

    bool execute(const std::string& line) {
        std::istringstream stream(line);
        std::vector<std::string> parts;
        std::string token;

        while (stream >> token) {
            parts.push_back(token);
        }

        if (parts.empty()) {
            return true;
        }

        const std::string command = parts[0];

        try {
            if (command == "namespace") {
                if (parts.size() != 2) {
                    throw ScopeError("Usage: namespace NAME");
                }

                createNamespace(parts[1]);
                std::cout << "Active namespace: "
                          << parts[1] << '\n';
            }
            else if (command == "enter") {
                if (parts.size() != 1) {
                    throw ScopeError("Usage: enter");
                }

                enterScope();
                std::cout << "Entered scope "
                          << active().current->id << '\n';
            }
            else if (command == "exit") {
                if (parts.size() != 1) {
                    throw ScopeError("Usage: exit");
                }

                exitScope();
                std::cout << "Returned to scope "
                          << active().current->id << '\n';
            }
            else if (command == "let") {
                if (parts.size() != 3) {
                    throw ScopeError("Usage: let NAME VALUE");
                }

                declare(parts[1], parts[2]);
                std::cout << "Declared " << parts[1] << '\n';
            }
            else if (command == "set") {
                if (parts.size() != 3) {
                    throw ScopeError("Usage: set NAME VALUE");
                }

                assign(parts[1], parts[2]);
                std::cout << "Updated " << parts[1] << '\n';
            }
            else if (command == "get") {
                if (parts.size() != 2) {
                    throw ScopeError(
                        "Usage: get NAME or NAMESPACE::NAME"
                    );
                }

                std::cout << lookup(parts[1]) << '\n';
            }
            else if (command == "show") {
                if (parts.size() != 1) {
                    throw ScopeError("Usage: show");
                }

                show();
            }
            else if (command == "help") {
                std::cout
                    << "Commands:\n"
                    << "  namespace NAME\n"
                    << "  enter\n"
                    << "  exit\n"
                    << "  let NAME VALUE\n"
                    << "  set NAME VALUE\n"
                    << "  get NAME\n"
                    << "  get NAMESPACE::NAME\n"
                    << "  show\n"
                    << "  help\n"
                    << "  quit\n";
            }
            else if (command == "quit" || command == "exit!") {
                return false;
            }
            else {
                throw ScopeError("Unknown command: " + command);
            }
        }
        catch (const ScopeError& error) {
            std::cerr << "Error: " << error.what() << '\n';
        }

        return true;
    }

    void runDemo() {
        createNamespace("global");
        declare("language", "C++");
        declare("version", "17");

        enterScope();
        declare("language", "Python");

        if (lookup("language") != "Python") {
            throw ScopeError("Shadowing test failed.");
        }

        enterScope();
        declare("language", "JavaScript");

        if (lookup("language") != "JavaScript") {
            throw ScopeError("Nested scope test failed.");
        }

        exitScope();

        if (lookup("language") != "Python") {
            throw ScopeError("Parent scope restoration failed.");
        }

        exitScope();

        if (lookup("language") != "C++") {
            throw ScopeError("Root scope restoration failed.");
        }

        createNamespace("database");
        declare("language", "SQL");

        if (lookup("global::language") != "C++") {
            throw ScopeError("Qualified lookup test failed.");
        }

        if (lookup("language") != "SQL") {
            throw ScopeError("Namespace isolation test failed.");
        }

        std::cout << "All demonstration assertions passed.\n";
    }
};

int main(int argc, char* argv[]) {
    try {
        ScopeManager manager;

        if (argc == 2 &&
            std::string(argv[1]) == "--demo") {
            manager.runDemo();
            return 0;
        }

        if (argc != 1) {
            std::cerr
                << "Usage: namespaces_scope [--demo]\n";
            return 2;
        }

        std::cout
            << "Namespace and Lexical Scope Manager\n"
            << "Type 'help' for available commands.\n"
            << "Type 'quit' to terminate.\n";

        std::string line;

        while (true) {
            std::cout << "> ";

            if (!std::getline(std::cin, line)) {
                break;
            }

            if (!manager.execute(line)) {
                break;
            }
        }
    }
    catch (const std::exception& error) {
        std::cerr << "Fatal error: " << error.what() << '\n';
        return 1;
    }

    return 0;
}
