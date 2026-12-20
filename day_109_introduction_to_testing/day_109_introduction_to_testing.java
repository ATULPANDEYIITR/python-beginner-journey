import java.util.List;

/**
 * Day 109: Introduction to software testing.
 *
 * This self-contained test harness demonstrates test cases, assertions,
 * negative testing, and boundary-value analysis. Later examples explain how
 * the same checks can be expressed with JUnit.
 */
class Day109IntroductionToTesting {
    static double calculateAverage(List<Double> values) {
        if (values == null || values.isEmpty()) {
            throw new IllegalArgumentException("values must not be empty");
        }
        return values.stream().mapToDouble(Double::doubleValue).average()
            .orElseThrow();
    }

    static String classifyScore(int score) {
        if (score < 0 || score > 100) {
            throw new IllegalArgumentException("score must be between 0 and 100");
        }
        if (score >= 90) return "excellent";
        if (score >= 60) return "pass";
        return "needs improvement";
    }

    interface Test {
        void run();
    }

    static void check(boolean condition, String message) {
        if (!condition) throw new AssertionError(message);
    }

    static void expectException(Class<? extends Throwable> expected, Test action) {
        try {
            action.run();
        } catch (Throwable actual) {
            if (expected.isInstance(actual)) return;
            throw new AssertionError("Unexpected exception: " + actual, actual);
        }
        throw new AssertionError("Expected " + expected.getSimpleName());
    }

    public static void main(String[] args) {
        int passed = 0;
        int failed = 0;

        Test[] tests = {
            () -> check(
                calculateAverage(List.of(10.0, 20.0, 30.0)) == 20.0,
                "average should equal 20"
            ),
            () -> expectException(
                IllegalArgumentException.class,
                () -> calculateAverage(List.of())
            ),
            () -> {
                check(classifyScore(59).equals("needs improvement"), "59 boundary");
                check(classifyScore(60).equals("pass"), "60 boundary");
                check(classifyScore(89).equals("pass"), "89 boundary");
                check(classifyScore(90).equals("excellent"), "90 boundary");
                check(classifyScore(100).equals("excellent"), "100 boundary");
            },
            () -> expectException(
                IllegalArgumentException.class,
                () -> classifyScore(101)
            )
        };

        String[] names = {
            "average happy path",
            "empty average input",
            "score boundary values",
            "out-of-range score"
        };

        for (int index = 0; index < tests.length; index++) {
            try {
                tests[index].run();
                passed++;
                System.out.println("PASS: " + names[index]);
            } catch (Throwable error) {
                failed++;
                System.err.println("FAIL: " + names[index] + " - " + error);
            }
        }

        System.out.println("\nSummary: " + passed + " passed, " + failed + " failed");
        if (failed > 0) System.exit(1);
    }
}
