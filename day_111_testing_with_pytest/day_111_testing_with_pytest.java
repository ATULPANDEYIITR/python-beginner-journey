import java.util.List;

/**
 * Day 111: Parameterised tests, fixtures, and dependency injection.
 *
 * This dependency-free file mirrors pytest concepts using the JDK. In a real
 * Java project, use JUnit 5 parameterised tests and lifecycle annotations.
 */
class Day111TestingWithPytest {
    static String normaliseUsername(String value) {
        if (value == null) throw new IllegalArgumentException("username is required");
        String cleaned = value.trim().toLowerCase();
        if (cleaned.isEmpty()) throw new IllegalArgumentException("username is empty");
        if (cleaned.chars().anyMatch(Character::isWhitespace)) {
            throw new IllegalArgumentException("username contains whitespace");
        }
        return cleaned;
    }

    interface Fetcher {
        String fetch(String endpoint);
    }

    static String fetchDisplayName(Fetcher fetcher, int userId) {
        if (userId <= 0) throw new IllegalArgumentException("user id must be positive");
        String name = fetcher.fetch("/users/" + userId).trim();
        if (name.isEmpty()) throw new IllegalStateException("display name is missing");
        return name;
    }

    static void check(boolean condition, String message) {
        if (!condition) throw new AssertionError(message);
    }

    static void expectFailure(Runnable action) {
        try { action.run(); }
        catch (RuntimeException expected) { return; }
        throw new AssertionError("Expected an exception");
    }

    public static void main(String[] args) {
        int passed = 0, failed = 0;
        List<String[]> cases = List.of(
            new String[]{"Asha", "asha"},
            new String[]{"  RAVI  ", "ravi"},
            new String[]{"Mira_21", "mira_21"}
        );

        try {
            for (String[] entry : cases) {
                check(normaliseUsername(entry[0]).equals(entry[1]), "parameter case failed");
            }
            passed++; System.out.println("PASS: parameterised username cases");
        } catch (Throwable error) {
            failed++; System.err.println("FAIL: parameterised cases - " + error);
        }

        try {
            expectFailure(() -> normaliseUsername("two words"));
            passed++; System.out.println("PASS: invalid username");
        } catch (Throwable error) {
            failed++; System.err.println("FAIL: invalid username - " + error);
        }

        try {
            List<String> calls = new java.util.ArrayList<>();
            Fetcher fake = endpoint -> {
                calls.add(endpoint);
                return " Asha Pandey ";
            };
            check(fetchDisplayName(fake, 7).equals("Asha Pandey"), "wrong display name");
            check(calls.equals(List.of("/users/7")), "fake was called unexpectedly");
            passed++; System.out.println("PASS: injected fake dependency");
        } catch (Throwable error) {
            failed++; System.err.println("FAIL: fake dependency - " + error);
        }

        System.out.println("\nSummary: " + passed + " passed, " + failed + " failed");
        if (failed > 0) System.exit(1);
    }
}
