import java.util.Map;
import java.util.Scanner;
import java.util.TreeMap;
import java.util.regex.Pattern;

/*
 * Namespaces and Scope in Detail
 * Java 17 implementation of a lexical scope manager.
 *
 * Features:
 * - Independent namespaces.
 * - Nested lexical scopes.
 * - Variable declaration and shadowing.
 * - Lexical name resolution.
 * - Assignment to nearest declaration.
 * - Namespace-qualified lookup.
 * - Visible-variable inspection.
 */

public class NamespacesScope {

    private static final Pattern IDENTIFIER =
            Pattern.compile("[A-Za-z_][A-Za-z0-9_]*");

    static class ScopeError extends RuntimeException {
        ScopeError(String message) {
            super(message);
        }
    }

    static class Scope {
        final int id;
        final Scope parent;
        final Map<String, String> variables = new TreeMap<>();

        Scope(int id, Scope parent) {
            this.id = id;
            this.parent = parent;
        }

        Scope resolve(String name) {
            Scope current = this;

            while (current != null) {
                if (current.variables.containsKey(name)) {
                    return current;
                }

                current = current.parent;
            }

            return null;
        }
    }

    static class Namespace {
        final String name;
        final Scope root;
        Scope current;

        Namespace(String name, int rootId) {
            this.name = name;
            this.root = new Scope(rootId, null);
            this.current = root;
        }

        void enter(int scopeId) {
            current = new Scope(scopeId, current);
        }

        void exit() {
            if (current.parent == null) {
                throw new ScopeError(
                        "Cannot exit the root scope."
                );
            }

            current = current.parent;
        }

        void declare(String name, String value) {
            if (current.variables.containsKey(name)) {
                throw new ScopeError(
                        "Variable '" + name +
                        "' already declared in this scope."
                );
            }

            current.variables.put(name, value);
        }

        void assign(String name, String value) {
            Scope target = current.resolve(name);

            if (target == null) {
                throw new ScopeError(
                        "Variable '" + name + "' is not declared."
                );
            }

            target.variables.put(name, value);
        }

        String lookup(String name) {
            Scope target = current.resolve(name);

            if (target == null) {
                throw new ScopeError(
                        "Variable '" + name + "' not found."
                );
            }

            return target.variables.get(name);
        }

        Map<String, String> visibleVariables() {
            Map<String, String> result = new TreeMap<>();
            Scope scope = current;

            while (scope != null) {
                for (Map.Entry<String, String> entry :
                        scope.variables.entrySet()) {
                    result.putIfAbsent(
                            entry.getKey(),
                            entry.getValue()
                    );
                }

                scope = scope.parent;
            }

            return result;
        }
    }

    static class ScopeManager {
        private final Map<String, Namespace> namespaces =
                new TreeMap<>();

        private String activeNamespace;
        private int nextScopeId = 1;

        static void validateIdentifier(String name) {
            if (name == null ||
                    !IDENTIFIER.matcher(name).matches()) {
                throw new ScopeError(
                        "Invalid identifier: '" + name + "'."
                );
            }
        }

        void createNamespace(String name) {
            validateIdentifier(name);

            namespaces.computeIfAbsent(
                    name,
                    key -> new Namespace(key, nextScopeId++)
            );

            activeNamespace = name;
        }

        Namespace active() {
            if (activeNamespace == null) {
                throw new ScopeError(
                        "Create or select a namespace first."
                );
            }

            return namespaces.get(activeNamespace);
        }

        void enterScope() {
            active().enter(nextScopeId++);
        }

        void exitScope() {
            active().exit();
        }

        void declare(String name, String value) {
            validateIdentifier(name);
            active().declare(name, value);
        }

        void assign(String name, String value) {
            validateIdentifier(name);
            active().assign(name, value);
        }

        String lookup(String reference) {
            int separator = reference.indexOf("::");

            if (separator >= 0) {
                if (reference.indexOf(
                        "::", separator + 2
                ) >= 0) {
                    throw new ScopeError(
                            "Invalid qualified variable reference."
                    );
                }

                String namespaceName =
                        reference.substring(0, separator);

                String variableName =
                        reference.substring(separator + 2);

                validateIdentifier(namespaceName);
                validateIdentifier(variableName);

                Namespace namespace =
                        namespaces.get(namespaceName);

                if (namespace == null) {
                    throw new ScopeError(
                            "Namespace '" + namespaceName +
                            "' does not exist."
                    );
                }

                Scope target =
                        namespace.root.resolve(variableName);

                if (target == null) {
                    throw new ScopeError(
                            "Variable '" + reference + "' not found."
                    );
                }

                return target.variables.get(variableName);
            }

            validateIdentifier(reference);
            return active().lookup(reference);
        }

        void show() {
            Namespace namespace = active();

            System.out.println(
                    "Namespace: " + namespace.name +
                    " | Scope ID: " + namespace.current.id
            );

            Map<String, String> variables =
                    namespace.visibleVariables();

            if (variables.isEmpty()) {
                System.out.println("(No visible variables)");
                return;
            }

            variables.forEach(
                    (name, value) ->
                            System.out.println(name + " = " + value)
            );
        }

        boolean execute(String line) {
            String trimmed = line.trim();

            if (trimmed.isEmpty()) {
                return true;
            }

            String[] parts = trimmed.split("\\s+");
            String command = parts[0].toLowerCase();

            try {
                switch (command) {
                    case "namespace":
                        requireCount(parts, 2, "namespace NAME");
                        createNamespace(parts[1]);
                        System.out.println(
                                "Active namespace: " + parts[1]
                        );
                        break;

                    case "enter":
                        requireCount(parts, 1, "enter");
                        enterScope();
                        System.out.println(
                                "Entered scope " +
                                active().current.id
                        );
                        break;

                    case "exit":
                        requireCount(parts, 1, "exit");
                        exitScope();
                        System.out.println(
                                "Returned to scope " +
                                active().current.id
                        );
                        break;

                    case "let":
                        requireCount(parts, 3, "let NAME VALUE");
                        declare(parts[1], parts[2]);
                        System.out.println(
                                "Declared " + parts[1]
                        );
                        break;

                    case "set":
                        requireCount(parts, 3, "set NAME VALUE");
                        assign(parts[1], parts[2]);
                        System.out.println(
                                "Updated " + parts[1]
                        );
                        break;

                    case "get":
                        requireCount(
                                parts,
                                2,
                                "get NAME or NAMESPACE::NAME"
                        );
                        System.out.println(lookup(parts[1]));
                        break;

                    case "show":
                        requireCount(parts, 1, "show");
                        show();
                        break;

                    case "help":
                        System.out.println(
                                "Commands:\n" +
                                "  namespace NAME\n" +
                                "  enter\n" +
                                "  exit\n" +
                                "  let NAME VALUE\n" +
                                "  set NAME VALUE\n" +
                                "  get NAME\n" +
                                "  get NAMESPACE::NAME\n" +
                                "  show\n" +
                                "  help\n" +
                                "  quit"
                        );
                        break;

                    case "quit":
                    case "exit!":
                        return false;

                    default:
                        throw new ScopeError(
                                "Unknown command: " + command
                        );
                }
            } catch (ScopeError error) {
                System.err.println(
                        "Error: " + error.getMessage()
                );
            }

            return true;
        }

        private static void requireCount(
                String[] parts,
                int expected,
                String usage
        ) {
            if (parts.length != expected) {
                throw new ScopeError("Usage: " + usage);
            }
        }

        void runDemo() {
            createNamespace("global");
            declare("language", "Java");
            declare("version", "17");

            enterScope();
            declare("language", "Python");

            if (!lookup("language").equals("Python")) {
                throw new ScopeError("Shadowing test failed.");
            }

            enterScope();
            declare("language", "JavaScript");

            if (!lookup("language").equals("JavaScript")) {
                throw new ScopeError("Nested scope test failed.");
            }

            exitScope();

            if (!lookup("language").equals("Python")) {
                throw new ScopeError(
                        "Parent scope restoration failed."
                );
            }

            exitScope();

            if (!lookup("language").equals("Java")) {
                throw new ScopeError(
                        "Root scope restoration failed."
                );
            }

            createNamespace("database");
            declare("language", "SQL");

            if (!lookup("global::language").equals("Java")) {
                throw new ScopeError(
                        "Qualified lookup test failed."
                );
            }

            if (!lookup("language").equals("SQL")) {
                throw new ScopeError(
                        "Namespace isolation test failed."
                );
            }

            System.out.println(
                    "All demonstration assertions passed."
            );
        }
    }

    public static void main(String[] args) {
        ScopeManager manager = new ScopeManager();

        if (args.length == 1 &&
                args[0].equals("--demo")) {
            manager.runDemo();
            return;
        }

        if (args.length != 0) {
            System.err.println(
                    "Usage: java NamespacesScope [--demo]"
            );
            System.exit(2);
        }

        System.out.println(
                "Namespace and Lexical Scope Manager"
        );
        System.out.println(
                "Type 'help' for available commands."
        );
        System.out.println(
                "Type 'quit' to terminate."
        );

        try (Scanner scanner = new Scanner(System.in)) {
            while (true) {
                System.out.print("> ");

                if (!scanner.hasNextLine()) {
                    break;
                }

                String line = scanner.nextLine();

                if (!manager.execute(line)) {
                    break;
                }
            }
        }
    }
}
