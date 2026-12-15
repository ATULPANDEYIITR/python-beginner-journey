import java.util.*;

/**
 * Java 17 Memory Management Simulator.
 *
 * Demonstrates:
 * - Heap object allocation
 * - Reference tracking
 * - Root management
 * - Mark-and-sweep garbage collection
 * - Memory accounting
 *
 * This is a logical memory model, not a replacement
 * for the JVM's native garbage collector.
 */

public class MemoryManagement {

    private static final class HeapObject {
        private final String id;
        private final long size;
        private final Set<String> references = new HashSet<>();

        private HeapObject(String id, long size) {
            this.id = id;
            this.size = size;
        }
    }

    private static final class MemoryManager {
        private final Map<String, HeapObject> heap = new HashMap<>();
        private final Set<String> roots = new HashSet<>();

        private final int maxObjects;
        private final long maxMemory;

        private long allocatedBytes = 0;
        private long totalAllocations = 0;
        private long totalCollections = 0;

        MemoryManager(int maxObjects, long maxMemory) {
            if (maxObjects <= 0 || maxMemory <= 0) {
                throw new IllegalArgumentException(
                    "Memory limits must be positive."
                );
            }

            this.maxObjects = maxObjects;
            this.maxMemory = maxMemory;
        }

        private static void validateId(String id) {
            if (id == null ||
                id.isEmpty() ||
                id.length() > 128 ||
                !id.matches("[a-zA-Z0-9_-]+")) {

                throw new IllegalArgumentException(
                    "Invalid object identifier."
                );
            }
        }

        private HeapObject requireObject(String id) {
            validateId(id);

            HeapObject object = heap.get(id);

            if (object == null) {
                throw new IllegalArgumentException(
                    "Unknown object: " + id
                );
            }

            return object;
        }

        void allocate(String id, long size) {
            validateId(id);

            if (heap.containsKey(id)) {
                throw new IllegalArgumentException(
                    "Object already exists."
                );
            }

            if (size <= 0 || size > maxMemory) {
                throw new IllegalArgumentException(
                    "Invalid allocation size."
                );
            }

            if (heap.size() >= maxObjects) {
                throw new IllegalStateException(
                    "Maximum object count exceeded."
                );
            }

            if (size > maxMemory - allocatedBytes) {
                throw new IllegalStateException(
                    "Heap memory limit exceeded."
                );
            }

            heap.put(id, new HeapObject(id, size));

            allocatedBytes += size;
            totalAllocations++;

            System.out.printf(
                "Allocated %s: %d bytes%n",
                id, size
            );
        }

        void addRoot(String id) {
            requireObject(id);
            roots.add(id);

            System.out.println("Root registered: " + id);
        }

        void removeRoot(String id) {
            if (!roots.remove(id)) {
                throw new IllegalArgumentException(
                    "Object is not a registered root."
                );
            }

            System.out.println("Root removed: " + id);
        }

        void link(String source, String target) {
            requireObject(source);
            requireObject(target);

            heap.get(source).references.add(target);

            System.out.printf(
                "Reference created: %s -> %s%n",
                source, target
            );
        }

        void unlink(String source, String target) {
            HeapObject object = requireObject(source);

            if (!object.references.remove(target)) {
                throw new IllegalArgumentException(
                    "Reference does not exist."
                );
            }

            System.out.printf(
                "Reference removed: %s -> %s%n",
                source, target
            );
        }

        List<String> collect() {
            Set<String> reachable = new HashSet<>();
            Deque<String> stack = new ArrayDeque<>(roots);

            // Mark phase.
            while (!stack.isEmpty()) {
                String current = stack.pop();

                if (!reachable.add(current)) {
                    continue;
                }

                stack.addAll(heap.get(current).references);
            }

            // Sweep phase.
            List<String> garbage = new ArrayList<>();
            long reclaimed = 0;

            Iterator<Map.Entry<String, HeapObject>> iterator =
                heap.entrySet().iterator();

            while (iterator.hasNext()) {
                Map.Entry<String, HeapObject> entry = iterator.next();

                if (!reachable.contains(entry.getKey())) {
                    garbage.add(entry.getKey());
                    reclaimed += entry.getValue().size;
                    iterator.remove();
                }
            }

            allocatedBytes -= reclaimed;
            totalCollections++;

            System.out.printf(
                "GC completed: %d objects removed, %d bytes reclaimed.%n",
                garbage.size(), reclaimed
            );

            if (!garbage.isEmpty()) {
                System.out.println(
                    "Collected: " + String.join(", ", garbage)
                );
            }

            return garbage;
        }

        void stats() {
            System.out.println("\n--- Memory Statistics ---");
            System.out.println("Heap objects:       " + heap.size());
            System.out.println("Root references:    " + roots.size());
            System.out.println("Allocated memory:   " + allocatedBytes + " bytes");
            System.out.println("Total allocations:  " + totalAllocations);
            System.out.println("GC executions:      " + totalCollections);
            System.out.println("Maximum objects:    " + maxObjects);
            System.out.println("Maximum memory:     " + maxMemory + " bytes");
            System.out.println("-------------------------\n");
        }
    }

    private static boolean runCommand(
        MemoryManager manager,
        String[] parts
    ) {
        if (parts.length == 0) {
            return true;
        }

        String command = parts[0].toUpperCase(Locale.ROOT);

        try {
            switch (command) {
                case "ALLOC" -> {
                    if (parts.length != 3) {
                        throw new IllegalArgumentException(
                            "Usage: ALLOC id size"
                        );
                    }

                    if (!parts[2].matches("[0-9]+")) {
                        throw new IllegalArgumentException(
                            "Invalid allocation size."
                        );
                    }

                    manager.allocate(parts[1], Long.parseLong(parts[2]));
                }

                case "ROOT" -> {
                    if (parts.length != 2) {
                        throw new IllegalArgumentException("Usage: ROOT id");
                    }

                    manager.addRoot(parts[1]);
                }

                case "UNROOT" -> {
                    if (parts.length != 2) {
                        throw new IllegalArgumentException("Usage: UNROOT id");
                    }

                    manager.removeRoot(parts[1]);
                }

                case "LINK" -> {
                    if (parts.length != 3) {
                        throw new IllegalArgumentException(
                            "Usage: LINK source target"
                        );
                    }

                    manager.link(parts[1], parts[2]);
                }

                case "UNLINK" -> {
                    if (parts.length != 3) {
                        throw new IllegalArgumentException(
                            "Usage: UNLINK source target"
                        );
                    }

                    manager.unlink(parts[1], parts[2]);
                }

                case "GC" -> {
                    if (parts.length != 1) {
                        throw new IllegalArgumentException("Usage: GC");
                    }

                    manager.collect();
                }

                case "STATS" -> {
                    if (parts.length != 1) {
                        throw new IllegalArgumentException("Usage: STATS");
                    }

                    manager.stats();
                }

                case "QUIT" -> {
                    return false;
                }

                default -> throw new IllegalArgumentException(
                    "Unknown command."
                );
            }
        } catch (NumberFormatException error) {
            System.err.println("Error: Numeric value is out of range.");
        } catch (IllegalArgumentException | IllegalStateException error) {
            System.err.println("Error: " + error.getMessage());
        }

        return true;
    }

    public static void main(String[] args) {
        MemoryManager manager = new MemoryManager(
            100_000,
            1_000_000_000L
        );

        System.out.println("Java 17 Memory Management Simulator");
        System.out.println(
            "Commands: ALLOC, ROOT, UNROOT, LINK, UNLINK, GC, STATS, QUIT"
        );

        try (Scanner scanner = new Scanner(System.in)) {
            while (true) {
                System.out.print("memory> ");

                if (!scanner.hasNextLine()) {
                    break;
                }

                String line = scanner.nextLine().trim();

                if (line.isEmpty()) {
                    continue;
                }

                String[] parts = line.split("\\s+");

                if (parts.length > 3) {
                    System.err.println("Error: Too many arguments.");
                    continue;
                }

                if (!runCommand(manager, parts)) {
                    break;
                }
            }
        }

        System.out.println("Memory manager terminated.");
    }
}
