#include <iostream>
#include <string>
#include <unordered_map>
#include <unordered_set>
#include <vector>
#include <stack>
#include <limits>
#include <stdexcept>
#include <cstdint>
#include <sstream>
#include <algorithm>

using namespace std;

/*
 * C++17 Memory Management Simulator
 *
 * Demonstrates:
 * - Heap allocation
 * - Reference graph management
 * - Root tracking
 * - Mark-and-sweep garbage collection
 * - Memory statistics
 *
 * Uses RAII through standard library containers.
 */

struct HeapObject {
    string id;
    uint64_t size;
    unordered_set<string> references;
};

class MemoryManager {
private:
    unordered_map<string, HeapObject> heap;
    unordered_set<string> roots;

    size_t maxObjects;
    uint64_t maxMemory;
    uint64_t allocatedBytes = 0;

    uint64_t totalAllocations = 0;
    uint64_t totalCollections = 0;

    static void validateId(const string& id) {
        if (id.empty() || id.size() > 128) {
            throw invalid_argument("Invalid object identifier.");
        }

        for (unsigned char c : id) {
            if (!(isalnum(c) || c == '_' || c == '-')) {
                throw invalid_argument(
                    "Identifiers must be alphanumeric."
                );
            }
        }
    }

    void requireObject(const string& id) const {
        validateId(id);

        if (heap.find(id) == heap.end()) {
            throw invalid_argument("Unknown object: " + id);
        }
    }

public:
    explicit MemoryManager(
        size_t objectLimit = 100000,
        uint64_t memoryLimit = 1000000000
    ) : maxObjects(objectLimit), maxMemory(memoryLimit) {

        if (maxObjects == 0 || maxMemory == 0) {
            throw invalid_argument("Memory limits must be positive.");
        }
    }

    void allocate(const string& id, uint64_t size) {
        validateId(id);

        if (heap.count(id)) {
            throw invalid_argument("Object already exists.");
        }

        if (size == 0 || size > maxMemory) {
            throw invalid_argument("Invalid allocation size.");
        }

        if (heap.size() >= maxObjects) {
            throw runtime_error("Maximum object count exceeded.");
        }

        if (size > maxMemory - allocatedBytes) {
            throw runtime_error("Heap memory limit exceeded.");
        }

        heap.emplace(id, HeapObject{id, size, {}});

        allocatedBytes += size;
        ++totalAllocations;

        cout << "Allocated " << id << ": "
             << size << " bytes\n";
    }

    void addRoot(const string& id) {
        requireObject(id);
        roots.insert(id);

        cout << "Root registered: " << id << '\n';
    }

    void removeRoot(const string& id) {
        if (roots.erase(id) == 0) {
            throw invalid_argument("Object is not a registered root.");
        }

        cout << "Root removed: " << id << '\n';
    }

    void link(const string& source, const string& target) {
        requireObject(source);
        requireObject(target);

        heap.at(source).references.insert(target);

        cout << "Reference created: "
             << source << " -> " << target << '\n';
    }

    void unlink(const string& source, const string& target) {
        requireObject(source);

        auto& references = heap.at(source).references;

        if (references.erase(target) == 0) {
            throw invalid_argument("Reference does not exist.");
        }

        cout << "Reference removed: "
             << source << " -> " << target << '\n';
    }

    vector<string> collect() {
        unordered_set<string> reachable;
        stack<string> pending;

        // Mark phase.
        for (const auto& root : roots) {
            pending.push(root);
        }

        while (!pending.empty()) {
            string current = pending.top();
            pending.pop();

            if (!reachable.insert(current).second) {
                continue;
            }

            for (const auto& target : heap.at(current).references) {
                if (!reachable.count(target)) {
                    pending.push(target);
                }
            }
        }

        // Sweep phase.
        vector<string> garbage;
        uint64_t reclaimed = 0;

        for (auto it = heap.begin(); it != heap.end();) {
            if (!reachable.count(it->first)) {
                garbage.push_back(it->first);
                reclaimed += it->second.size;
                it = heap.erase(it);
            } else {
                ++it;
            }
        }

        allocatedBytes -= reclaimed;
        ++totalCollections;

        cout << "GC completed: " << garbage.size()
             << " objects removed, "
             << reclaimed << " bytes reclaimed.\n";

        if (!garbage.empty()) {
            cout << "Collected: ";

            for (size_t i = 0; i < garbage.size(); ++i) {
                cout << garbage[i];

                if (i + 1 < garbage.size()) {
                    cout << ", ";
                }
            }

            cout << '\n';
        }

        return garbage;
    }

    void stats() const {
        cout << "\n--- Memory Statistics ---\n";
        cout << "Heap objects:       " << heap.size() << '\n';
        cout << "Root references:    " << roots.size() << '\n';
        cout << "Allocated memory:   " << allocatedBytes << " bytes\n";
        cout << "Total allocations:  " << totalAllocations << '\n';
        cout << "GC executions:      " << totalCollections << '\n';
        cout << "Maximum objects:    " << maxObjects << '\n';
        cout << "Maximum memory:     " << maxMemory << " bytes\n";
        cout << "-------------------------\n\n";
    }
};

bool runCommand(MemoryManager& manager, const vector<string>& parts) {
    if (parts.empty()) return true;

    const string& command = parts[0];

    try {
        if (command == "ALLOC" && parts.size() == 3) {
            if (parts[2].empty() ||
                !all_of(parts[2].begin(), parts[2].end(),
                    [](unsigned char c) { return isdigit(c); })) {
                throw invalid_argument("Invalid allocation size.");
            }

            size_t consumed = 0;
            unsigned long long size = stoull(parts[2], &consumed);

            if (consumed != parts[2].size()) {
                throw invalid_argument("Invalid allocation size.");
            }

            manager.allocate(parts[1], size);
        }
        else if (command == "ROOT" && parts.size() == 2) {
            manager.addRoot(parts[1]);
        }
        else if (command == "UNROOT" && parts.size() == 2) {
            manager.removeRoot(parts[1]);
        }
        else if (command == "LINK" && parts.size() == 3) {
            manager.link(parts[1], parts[2]);
        }
        else if (command == "UNLINK" && parts.size() == 3) {
            manager.unlink(parts[1], parts[2]);
        }
        else if (command == "GC" && parts.size() == 1) {
            manager.collect();
        }
        else if (command == "STATS" && parts.size() == 1) {
            manager.stats();
        }
        else if (command == "QUIT" && parts.size() == 1) {
            return false;
        }
        else {
            throw invalid_argument("Invalid command or arguments.");
        }
    }
    catch (const exception& error) {
        cerr << "Error: " << error.what() << '\n';
    }

    return true;
}

int main() {
    try {
        MemoryManager manager;

        cout << "C++17 Memory Management Simulator\n";
        cout << "Commands: ALLOC, ROOT, UNROOT, LINK, UNLINK, GC, STATS, QUIT\n";

        string line;

        while (true) {
            cout << "memory> ";

            if (!getline(cin, line)) {
                break;
            }

            istringstream input(line);
            vector<string> parts;
            string token;

            while (input >> token) {
                parts.push_back(token);

                if (parts.size() > 4) {
                    break;
                }
            }

            if (!runCommand(manager, parts)) {
                break;
            }
        }

        cout << "Memory manager terminated.\n";
    }
    catch (const exception& error) {
        cerr << "Fatal error: " << error.what() << '\n';
        return 1;
    }

    return 0;
}
