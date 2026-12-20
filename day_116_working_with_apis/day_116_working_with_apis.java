import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;

/**
 * Day 116: Working with HTTP APIs in Java 17.
 *
 * A local JDK HTTP server provides predictable GET and POST endpoints. The
 * client uses HttpClient, explicit timeouts, status validation, and JSON text.
 */
class Day116WorkingWithApis {
    static void sendJson(HttpExchange exchange, int status, String body)
            throws IOException {
        byte[] bytes = body.getBytes(StandardCharsets.UTF_8);
        exchange.getResponseHeaders().set("Content-Type", "application/json; charset=utf-8");
        exchange.sendResponseHeaders(status, bytes.length);
        try (var output = exchange.getResponseBody()) {
            output.write(bytes);
        }
    }

    static HttpServer createServer() throws IOException {
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/health", exchange -> {
            if (!exchange.getRequestMethod().equals("GET")) {
                sendJson(exchange, 405, "{\"error\":\"method not allowed\"}");
                return;
            }
            sendJson(exchange, 200, "{\"status\":\"ok\",\"service\":\"day-116\"}");
        });
        server.createContext("/items/7", exchange ->
            sendJson(exchange, 200, "{\"id\":7,\"name\":\"Notebook\"}")
        );
        server.createContext("/echo", exchange -> {
            if (!exchange.getRequestMethod().equals("POST")) {
                sendJson(exchange, 405, "{\"error\":\"method not allowed\"}");
                return;
            }
            byte[] body = exchange.getRequestBody().readNBytes(4097);
            if (body.length > 4096) {
                sendJson(exchange, 413, "{\"error\":\"request too large\"}");
                return;
            }
            String json = new String(body, StandardCharsets.UTF_8);
            sendJson(exchange, 200, "{\"received\":" + json + "}");
        });
        server.createContext("/", exchange ->
            sendJson(exchange, 404, "{\"error\":\"resource not found\"}")
        );
        return server;
    }

    static HttpResponse<String> send(HttpClient client, HttpRequest request)
            throws IOException, InterruptedException {
        return client.send(request, HttpResponse.BodyHandlers.ofString());
    }

    public static void main(String[] args) {
        HttpServer server = null;
        try {
            server = createServer();
            server.start();
            int port = server.getAddress().getPort();
            String base = "http://127.0.0.1:" + port;

            HttpClient client = HttpClient.newBuilder()
                .connectTimeout(Duration.ofSeconds(3))
                .build();

            HttpRequest healthRequest = HttpRequest.newBuilder()
                .uri(URI.create(base + "/health"))
                .timeout(Duration.ofSeconds(3))
                .header("Accept", "application/json")
                .GET().build();

            HttpResponse<String> health = send(client, healthRequest);
            if (health.statusCode() != 200 || !health.body().contains("\"ok\"")) {
                throw new IllegalStateException("health request failed");
            }

            HttpRequest postRequest = HttpRequest.newBuilder()
                .uri(URI.create(base + "/echo"))
                .timeout(Duration.ofSeconds(3))
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(
                    "{\"course\":\"Python\",\"day\":116}"
                )).build();

            HttpResponse<String> echo = send(client, postRequest);
            if (echo.statusCode() != 200 || !echo.body().contains("\"day\":116")) {
                throw new IllegalStateException("POST request failed");
            }

            System.out.println("GET /health: " + health.body());
            System.out.println("POST /echo: " + echo.body());
            System.out.println("All Day 116 API checks passed.");
        } catch (Exception error) {
            System.err.println("API demonstration failed: " + error.getMessage());
            System.exit(1);
        } finally {
            if (server != null) server.stop(0);
        }
    }
}
