"use strict";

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

const readline = require("node:readline");

function validateAscii(value, name) {
    if (/[^\x00-\x7F]/.test(value)) {
        throw new Error(`${name} must contain ASCII characters only.`);
    }
}

function buildLPS(pattern) {
    const lps = new Array(pattern.length).fill(0);

    let length = 0;
    let index = 1;

    while (index < pattern.length) {
        if (pattern[index] === pattern[length]) {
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

function kmpSearch(text, pattern) {
    validateAscii(text, "Text");
    validateAscii(pattern, "Pattern");

    if (pattern.length === 0) {
        return Array.from(
            { length: text.length + 1 },
            (_, index) => index
        );
    }

    if (pattern.length > text.length) {
        return [];
    }

    const lps = buildLPS(pattern);
    const matches = [];

    let textIndex = 0;
    let patternIndex = 0;

    while (textIndex < text.length) {
        if (text[textIndex] === pattern[patternIndex]) {
            textIndex++;
            patternIndex++;

            if (patternIndex === pattern.length) {
                matches.push(textIndex - patternIndex);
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

async function main() {
    const rl = readline.createInterface({
        input: process.stdin,
        crlfDelay: Infinity
    });

    const lines = [];

    try {
        for await (const line of rl) {
            lines.push(line);

            if (lines.length > 2) {
                throw new Error("Exactly two input lines are required.");
            }
        }

        if (lines.length !== 2) {
            throw new Error("Provide exactly two input lines: text and pattern.");
        }

        const [text, pattern] = lines;

        const matches = kmpSearch(text, pattern);

        console.log("Match positions:", JSON.stringify(matches));
        console.log("Total matches:", matches.length);

    } catch (error) {
        console.error("Input error:", error.message);
        process.exitCode = 1;
    } finally {
        rl.close();
    }
}

main();
