#include <iostream>
#include <string>
#include <vector>
#include <stdexcept>

using namespace std;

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

void validateASCII(const string& value, const string& name) {
    for (unsigned char character : value) {
        if (character > 127) {
            throw invalid_argument(
                name + " must contain ASCII characters only."
            );
        }
    }
}

vector<size_t> buildLPS(const string& pattern) {
    vector<size_t> lps(pattern.size(), 0);

    size_t length = 0;
    size_t index = 1;

    while (index < pattern.size()) {
        if (pattern[index] == pattern[length]) {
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

vector<size_t> kmpSearch(
    const string& text,
    const string& pattern
) {
    validateASCII(text, "Text");
    validateASCII(pattern, "Pattern");

    vector<size_t> matches;

    if (pattern.empty()) {
        matches.reserve(text.size() + 1);

        for (size_t i = 0; i <= text.size(); i++) {
            matches.push_back(i);
        }

        return matches;
    }

    if (pattern.size() > text.size()) {
        return matches;
    }

    const vector<size_t> lps = buildLPS(pattern);

    size_t textIndex = 0;
    size_t patternIndex = 0;

    while (textIndex < text.size()) {
        if (text[textIndex] == pattern[patternIndex]) {
            textIndex++;
            patternIndex++;

            if (patternIndex == pattern.size()) {
                matches.push_back(textIndex - patternIndex);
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

int main() {
    try {
        string text;
        string pattern;

        if (!getline(cin, text) || !getline(cin, pattern)) {
            throw invalid_argument(
                "Provide exactly two input lines: text and pattern."
            );
        }

        string extra;

        if (getline(cin, extra)) {
            throw invalid_argument(
                "Exactly two input lines are allowed."
            );
        }

        const vector<size_t> matches = kmpSearch(text, pattern);

        cout << "Match positions: [";

        for (size_t i = 0; i < matches.size(); i++) {
            if (i > 0) {
                cout << ", ";
            }

            cout << matches[i];
        }

        cout << "]\n";
        cout << "Total matches: " << matches.size() << '\n';

        return 0;

    } catch (const exception& error) {
        cerr << "Input error: " << error.what() << '\n';
        return 1;
    }
}
