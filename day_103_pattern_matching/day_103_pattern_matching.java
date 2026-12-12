import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.io.IOException;
import java.util.ArrayList;
import java.util.List;

/*
 * Pattern Matching using Knuth-Morris-Pratt (KMP) Algorithm.
 *
 * Input:
 *   Line 1: Text
 *   Line 2: Pattern
 *
 * Output:
 *   All zero-based starting positions of pattern occurrences.
 */

public class Main {

    private static void validateASCII(String value, String name) {
        for (int i = 0; i < value.length(); i++) {
            if (value.charAt(i) > 127) {
                throw new IllegalArgumentException(
                    name + " must contain ASCII characters only."
                );
            }
        }
    }

    private static int[] buildLPS(String pattern) {
        int[] lps = new int[pattern.length()];

        int length = 0;
        int index = 1;

        while (index < pattern.length()) {
            if (pattern.charAt(index) == pattern.charAt(length)) {
                length++;
                lps[index] = length;
                index++;
            } else if (length > 0) {
                length = lps[length - 1];
            } else {
                lps[index] = 0;
                index++;
            }
        }

        return lps;
    }

    public static List<Integer> kmpSearch(
        String text,
        String pattern
    ) {
        validateASCII(text, "Text");
        validateASCII(pattern, "Pattern");

        List<Integer> matches = new ArrayList<>();

        if (pattern.isEmpty()) {
            for (int i = 0; i <= text.length(); i++) {
                matches.add(i);
            }

            return matches;
        }

        if (pattern.length() > text.length()) {
            return matches;
        }

        int[] lps = buildLPS(pattern);

        int textIndex = 0;
        int patternIndex = 0;

        while (textIndex < text.length()) {
            if (
                text.charAt(textIndex) ==
                pattern.charAt(patternIndex)
            ) {
                textIndex++;
                patternIndex++;

                if (patternIndex == pattern.length()) {
                    matches.add(textIndex - patternIndex);
                    patternIndex = lps[patternIndex - 1];
                }
            } else if (patternIndex > 0) {
                patternIndex = lps[patternIndex - 1];
            } else {
                textIndex++;
            }
        }

        return matches;
    }

    public static void main(String[] args) {
        try {
            BufferedReader reader = new BufferedReader(
                new InputStreamReader(System.in)
            );

            String text = reader.readLine();
            String pattern = reader.readLine();

            if (text == null || pattern == null) {
                throw new IllegalArgumentException(
                    "Provide exactly two input lines: text and pattern."
                );
            }

            if (reader.readLine() != null) {
                throw new IllegalArgumentException(
                    "Exactly two input lines are allowed."
                );
            }

            List<Integer> matches = kmpSearch(text, pattern);

            System.out.println("Match positions: " + matches);
            System.out.println("Total matches: " + matches.size());

        } catch (IOException | IllegalArgumentException error) {
            System.err.println("Input error: " + error.getMessage());
            System.exit(1);
        } catch (OutOfMemoryError error) {
            System.err.println("Error: Insufficient memory.");
            System.exit(1);
        }
    }
}
