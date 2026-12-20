#!/usr/bin/env python3
"""Day 116: Working with HTTP APIs using only the Python standard library.

Run: python day_116_working_with_apis.py

A local server provides deterministic GET and POST endpoints. The client uses
urllib, JSON, explicit timeouts, status checks, and bounded request bodies.
No external network service or API key is required.
"""

from __future__ import annotations

import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from threading import Thread
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen


MAX_BODY_BYTES = 4096


class DemoApiHandler(BaseHTTPRequestHandler):
    def send_json(self, status: int, payload: dict[str, object]) -> None:
        encoded = json.dumps(payload).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(encoded)))
        self.end_headers()
        self.wfile.write(encoded)

    def do_GET(self) -> None:
        if self.path == "/health":
            self.send_json(200, {"status": "ok", "service": "day-116"})
        elif self.path == "/items/7":
            self.send_json(200, {"id": 7, "name": "Notebook"})
        else:
            self.send_json(404, {"error": "resource not found"})

    def do_POST(self) -> None:
        if self.path != "/echo":
            self.send_json(404, {"error": "endpoint not found"})
            return

        try:
            content_length = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            self.send_json(400, {"error": "invalid Content-Length"})
            return

        if content_length < 0 or content_length > MAX_BODY_BYTES:
            self.send_json(413, {"error": "request body is too large"})
            return

        raw_body = self.rfile.read(content_length)
        try:
            payload = json.loads(raw_body.decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError):
            self.send_json(400, {"error": "body must contain valid UTF-8 JSON"})
            return

        if not isinstance(payload, dict):
            self.send_json(400, {"error": "JSON body must be an object"})
            return

        self.send_json(200, {"received": payload})

    def log_message(self, format_string: str, *args: object) -> None:
        # Keep the example output focused. Production servers should use
        # structured, access-controlled logs with sensitive fields removed.
        return


def api_get(base_url: str, path: str) -> dict[str, object]:
    request = Request(base_url + path, headers={"Accept": "application/json"})
    try:
        with urlopen(request, timeout=3) as response:
            if response.status != 200:
                raise RuntimeError(f"unexpected HTTP status: {response.status}")
            return json.loads(response.read().decode("utf-8"))
    except HTTPError as error:
        detail = error.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"API returned HTTP {error.code}: {detail}") from error
    except URLError as error:
        raise RuntimeError(f"API connection failed: {error.reason}") from error


def api_post(base_url: str, path: str, payload: dict[str, object]) -> dict[str, object]:
    body = json.dumps(payload).encode("utf-8")
    request = Request(
        base_url + path,
        data=body,
        headers={
            "Accept": "application/json",
            "Content-Type": "application/json",
        },
        method="POST",
    )
    with urlopen(request, timeout=3) as response:
        return json.loads(response.read().decode("utf-8"))


def main() -> None:
    server = ThreadingHTTPServer(("127.0.0.1", 0), DemoApiHandler)
    worker = Thread(target=server.serve_forever, daemon=True)
    worker.start()
    base_url = f"http://127.0.0.1:{server.server_port}"

    try:
        health = api_get(base_url, "/health")
        item = api_get(base_url, "/items/7")
        echo = api_post(base_url, "/echo", {"course": "Python", "day": 116})

        assert health["status"] == "ok"
        assert item["name"] == "Notebook"
        assert echo["received"]["day"] == 116

        print("GET /health:", health)
        print("GET /items/7:", item)
        print("POST /echo:", echo)

        try:
            api_get(base_url, "/missing")
        except RuntimeError as error:
            print("Expected API error:", error)
        else:
            raise AssertionError("Unknown endpoint should return HTTP 404")
    finally:
        server.shutdown()
        server.server_close()
        worker.join(timeout=2)

    print("All Day 116 API checks passed.")


if __name__ == "__main__":
    main()
