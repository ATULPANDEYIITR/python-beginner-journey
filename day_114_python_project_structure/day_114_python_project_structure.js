"use strict";

/*
 * Day 114: Project structure generator in Node.js.
 *
 * Preview: node day_114_python_project_structure.js
 * Create:  node day_114_python_project_structure.js --create
 *
 * This example uses only Node's built-in filesystem modules. It refuses to
 * overwrite a non-empty target directory.
 */

const fs = require("node:fs");
const path = require("node:path");

const FILES = {
    "src/sample_app/index.js": '"use strict";\n\nfunction main() {\n    console.log("Sample application is ready.");\n}\n\nmain();\n',
    "tests/main.test.js": '"use strict";\nconst assert = require("node:assert/strict");\nassert.equal(typeof require("../src/sample_app/index.js"), "object");\n',
    "docs/architecture.md": "# Architecture\n\nKeep application logic, tests, documentation, and schema migrations in separate directories.\n",
    "migrations/001_initial.sql": "CREATE TABLE IF NOT EXISTS application_status (status_id INTEGER PRIMARY KEY, status_name TEXT NOT NULL UNIQUE);\n",
    "package.json": JSON.stringify({
        name: "sample-app",
        version: "1.0.0",
        private: true,
        scripts: { start: "node src/sample_app/index.js", test: "node --test" }
    }, null, 2) + "\n",
    ".gitignore": "node_modules/\ncoverage/\n.env\n",
    "README.md": "# Sample application\n\nRun npm test for the test suite and npm start for the application.\n"
};

function parseArguments(args) {
    const options = { create: false, target: "sample_project" };
    for (let index = 0; index < args.length; index++) {
        if (args[index] === "--create") options.create = true;
        else if (args[index] === "--target") {
            if (!args[index + 1]) throw new Error("--target requires a directory");
            options.target = args[++index];
        } else {
            throw new Error("Unknown argument: " + args[index]);
        }
    }
    return options;
}

function buildProject(target, create) {
    const absoluteTarget = path.resolve(target);
    if (fs.existsSync(absoluteTarget) &&
        fs.readdirSync(absoluteTarget).length > 0) {
        throw new Error("Refusing to overwrite a non-empty directory: " + absoluteTarget);
    }

    const paths = Object.keys(FILES).map(relative => path.join(absoluteTarget, relative));
    if (!create) {
        console.log("DRY RUN: no files were created.");
        paths.forEach(file => console.log("  " + path.relative(absoluteTarget, file)));
        return paths;
    }

    fs.mkdirSync(absoluteTarget, { recursive: true });
    for (const [relative, content] of Object.entries(FILES)) {
        const destination = path.join(absoluteTarget, relative);
        fs.mkdirSync(path.dirname(destination), { recursive: true });
        fs.writeFileSync(destination, content, { encoding: "utf8", flag: "wx" });
    }
    return paths;
}

try {
    const options = parseArguments(process.argv.slice(2));
    const paths = buildProject(options.target, options.create);
    console.log(options.create
        ? "Created " + paths.length + " files."
        : paths.length + " files would be created.");
} catch (error) {
    console.error("Project creation failed:", error.message);
    process.exitCode = 1;
}
