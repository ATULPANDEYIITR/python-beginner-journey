"use strict";

/*
 * Day 116: HTTP APIs with Node.js.
 * Run: node day_116_working_with_apis.js
 *
 * A local HTTP server avoids external services and API keys. The client uses
 * fetch, JSON, status checks, a timeout signal, and finally closes the server.
 */

const http = require("node:http");
const assert = require("node:assert/strict");

const MAX_BODY_BYTES = 4096;

function sendJson(response, status, payload) {
    const body = JSON.stringify(payload);
    response.writeHead(status, {
        "Content-Type": "application/json; charset=utf-8",
        "Content-Length": Buffer.byteLength(body)
    });
    response.end(body);
}

function createServer() {
    return http.createServer((request, response) => {
        if (request.method === "GET" && request.url === "/health") {
            sendJson(response, 200, { status: "ok", service: "day-116" });
            return;
        }
        if (request.method === "GET" && request.url === "/items/7") {
            sendJson(response, 200, { id: 7, name: "Notebook" });
            return;
        }
        if (request.method === "POST" && request.url === "/echo") {
            const chunks = [];
            let receivedBytes = 0;
            request.on("data", chunk => {
                receivedBytes += chunk.length;
                if (receivedBytes > MAX_BODY_BYTES) {
                    sendJson(response, 413, { error: "request body is too large" });
                    request.destroy();
                    return;
                }
                chunks.push(chunk);
            });
            request.on("end", () => {
                if (response.writableEnded) return;
                try {
                    const payload = JSON.parse(Buffer.concat(chunks).toString("utf8"));
                    if (!payload || Array.isArray(payload) || typeof payload !== "object") {
                        sendJson(response, 400, { error: "JSON body must be an object" });
                        return;
                    }
                    sendJson(response, 200, { received: payload });
                } catch {
                    sendJson(response, 400, { error: "invalid JSON body" });
                }
            });
            return;
        }
        sendJson(response, 404, { error: "resource not found" });
    });
}

async function requestJson(url, options = {}) {
    const response = await fetch(url, {
        ...options,
        signal: AbortSignal.timeout(3000)
    });
    const payload = await response.json();
    if (!response.ok) {
        throw new Error("HTTP " + response.status + ": " + (payload.error ?? "request failed"));
    }
    return payload;
}

async function main() {
    const server = createServer();
    await new Promise((resolve, reject) => {
        server.once("error", reject);
        server.listen(0, "127.0.0.1", resolve);
    });

    const address = server.address();
    const baseUrl = "http://127.0.0.1:" + address.port;

    try {
        const health = await requestJson(baseUrl + "/health");
        const item = await requestJson(baseUrl + "/items/7");
        const echo = await requestJson(baseUrl + "/echo", {
            method: "POST",
            headers: { "Content-Type": "application/json", Accept: "application/json" },
            body: JSON.stringify({ course: "Python", day: 116 })
        });

        assert.equal(health.status, "ok");
        assert.equal(item.name, "Notebook");
        assert.equal(echo.received.day, 116);

        console.log("GET /health:", health);
        console.log("GET /items/7:", item);
        console.log("POST /echo:", echo);

        try {
            await requestJson(baseUrl + "/missing");
        } catch (error) {
            console.log("Expected API error:", error.message);
        }
        console.log("All Day 116 API checks passed.");
    } finally {
        await new Promise((resolve, reject) =>
            server.close(error => error ? reject(error) : resolve())
        );
    }
}

main().catch(error => {
    console.error("API demonstration failed:", error);
    process.exitCode = 1;
});
