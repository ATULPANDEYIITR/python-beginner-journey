# Day 116: Working with APIs

## 1. Learning objective

An Application Programming Interface (API) defines how one software component requests data or actions from another component. Web APIs commonly use HTTP and exchange structured data such as JSON.

This day demonstrates a local HTTP API, a client, request validation, response handling, and API design concepts. The server runs on the local machine, so the examples do not depend on a public service, credentials, or internet access.

## 2. HTTP request and response

An HTTP request normally contains:

- A method such as GET, POST, PUT, PATCH, or DELETE.
- A resource path.
- Headers such as Accept and Content-Type.
- An optional request body.

The response contains a status code, response headers, and an optional body.

Common status codes include:

| Status | Meaning |
|---:|---|
| 200 | Request completed successfully |
| 201 | Resource created |
| 204 | Successful response with no body |
| 400 | Invalid request |
| 401 | Authentication required or invalid |
| 403 | Request is not permitted |
| 404 | Resource not found |
| 409 | Conflict with current resource state |
| 429 | Rate limit reached |
| 500 | Server-side failure |
| 503 | Service temporarily unavailable |

A client should inspect the status code. A valid JSON body alone does not mean that the request succeeded.

## 3. REST-style resource example

The local server exposes:

| Method | Path | Purpose |
|---|---|---|
| GET | /health | Check service availability |
| GET | /items/7 | Retrieve a sample item |
| POST | /echo | Validate and return a JSON object |

The POST endpoint checks the body size and rejects invalid JSON or non-object JSON values.

The examples use the loopback address 127.0.0.1 and an operating-system-assigned port.

## 4. Python implementation

The Python version uses ThreadingHTTPServer to run the local API and urllib.request as the client. The client specifies a timeout, requests JSON, validates status, decodes UTF-8, and handles HTTP and connection errors.

Run:

    python day_116_working_with_apis.py

The server is stopped in a finally block even when a client check fails.

## 5. Other implementations

### JavaScript

The Node.js version uses the built-in http module for the server and fetch for the client. It sets a timeout using AbortSignal.timeout and closes the server after the requests finish.

Run:

    node day_116_working_with_apis.js

### C++17

C++17 does not provide an HTTP client or JSON parser in its standard library. The example therefore models an API client boundary using an injected transport and a deterministic fake response. A real implementation can use libcurl or Boost.Beast and a JSON library such as nlohmann/json.

Compile:

    g++ -std=c++17 -Wall -Wextra -pedantic day_116_working_with_apis.cpp -o day116

### Java 17

The Java version uses the JDK HTTP server and java.net.http.HttpClient to make local HTTP requests. No third-party dependency is required.

Compile and run:

    javac day_116_working_with_apis.java
    java Day116WorkingWithApis

### PostgreSQL

The SQL version records endpoint contracts and request audit metadata using JSONB. SQL does not create the HTTP connection; an application service normally sends the request and persists the relevant result.

## 6. Authentication and API keys

Public and private APIs may use API keys, basic authentication, OAuth 2.0, signed requests, or another authentication method. Store credentials in environment variables or a secrets manager. Never commit tokens to source control or print them in logs.

Authentication and authorisation are different. Authentication identifies the caller. Authorisation determines which operations the caller may perform.

## 7. Reliability and security

A robust API client should:

- Set connection and read timeouts.
- Validate response status and content type.
- Limit response and request body sizes.
- Handle malformed JSON.
- Retry only when appropriate.
- Use idempotency keys for retryable write operations when supported.
- Respect rate limits and Retry-After headers.
- Avoid logging credentials or sensitive payloads.
- Validate server-side input even when the client already validates it.

Do not blindly retry every POST. The first request may have succeeded even when the response was lost, which can cause duplicate operations.

## 8. API documentation

Document each endpoint's method, path, parameters, headers, authentication, request schema, response schema, status codes, and error format. OpenAPI is a common format for describing HTTP APIs.

A stable API contract helps frontend, backend, and external teams work independently.

## 9. Learning outcomes

After Day 116, you should be able to explain HTTP methods and status codes, send GET and POST requests, exchange JSON, validate errors, use timeouts, understand authentication basics, and recognise why an API contract should be documented.
