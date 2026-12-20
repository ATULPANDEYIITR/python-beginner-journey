// Day 114: C++17 project structure and safe scaffold generation.
// Compile: g++ -std=c++17 -Wall -Wextra -pedantic file.cpp -o day114
// Run: ./day114 [--create] [target-directory]
//
// The default mode previews the folder layout. --create writes starter files.
// A non-empty target is rejected to prevent accidental overwrites.

#include <filesystem>
#include <fstream>
#include <iostream>
#include <map>
#include <stdexcept>
#include <string>

namespace fs = std::filesystem;

const std::map<std::string, std::string> files{
    {"src/app/main.cpp",
     "#include <iostream>\nint main() { std::cout << \"Application ready\\n\"; }\n"},
    {"tests/test_main.cpp",
     "// Place isolated unit tests here.\n"},
    {"docs/architecture.md",
     "# Architecture\n\nSeparate application logic, tests, documentation, and migrations.\n"},
    {"migrations/001_initial.sql",
     "CREATE TABLE IF NOT EXISTS application_status (status_id INTEGER PRIMARY KEY, status_name TEXT NOT NULL UNIQUE);\n"},
    {"CMakeLists.txt",
     "cmake_minimum_required(VERSION 3.16)\nproject(sample_app LANGUAGES CXX)\nset(CMAKE_CXX_STANDARD 17)\nadd_executable(sample_app src/app/main.cpp)\n"},
    {".gitignore", "build/\n*.o\n*.exe\n"},
    {"README.md", "# Sample C++ application\n\nConfigure with CMake, build, and run the generated executable.\n"}
};

void buildProject(const fs::path& target, bool create) {
    if (fs::exists(target) && !fs::is_directory(target)) {
        throw std::runtime_error("target exists and is not a directory");
    }
    if (fs::exists(target) && fs::directory_iterator(target) != fs::directory_iterator{}) {
        throw std::runtime_error("refusing to overwrite a non-empty directory");
    }

    if (!create) {
        std::cout << "DRY RUN: planned files\n";
        for (const auto& entry : files) std::cout << "  " << entry.first << '\n';
        return;
    }

    fs::create_directories(target);
    for (const auto& entry : files) {
        const fs::path destination = target / entry.first;
        fs::create_directories(destination.parent_path());
        std::ofstream output(destination);
        if (!output) throw std::runtime_error("cannot create " + destination.string());
        output << entry.second;
        if (!output) throw std::runtime_error("write failed for " + destination.string());
    }
    std::cout << "Created " << files.size() << " files under "
              << fs::absolute(target) << '\n';
}

int main(int argc, char* argv[]) {
    try {
        bool create = false;
        fs::path target = "sample_project";
        for (int index = 1; index < argc; ++index) {
            const std::string argument = argv[index];
            if (argument == "--create") create = true;
            else if (index == 1) target = argument;
            else throw std::invalid_argument("usage: day114 [--create] [target]");
        }
        buildProject(target, create);
        if (!create) std::cout << files.size() << " files would be created.\n";
    } catch (const std::exception& error) {
        std::cerr << "Project creation failed: " << error.what() << '\n';
        return 1;
    }
    return 0;
}
