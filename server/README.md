# Server module

## Overview and objective

The server module provides the application process. It serves a small static site, health and stats endpoints, WebSocket echo connections, and a per-instance SQLite counter using Node.js's native HTTP module. Broader operational behavior remains planned. Each replica should run the same code and differ through configuration such as its instance identifier and database location.

## Current implementation and use

The implementation is in `src/server.js`, with static assets in `public/`. It requires Node.js and the `ws` package.

From this directory, run `npm install` once, then `npm start`. The server listens on `0.0.0.0:3000` by default. Configure it with:

| Variable | Default | Purpose |
|---|---|---|
| `PORT` | `3000` | Listening port (1–65535) |
| `HOST` | `0.0.0.0` | Listening address |
| `INSTANCE_ID` | `local` | Identifier returned by health/stats and included in logs/response headers |
| `DATABASE_PATH` | `data/<instance-id>.sqlite` | SQLite file path; use a distinct file for each server instance |

`GET /health` returns JSON with `status`, `instanceId`, and `activeConnections`. `GET /stats` returns the persisted echo count and the time of the most recent echo for this instance. `GET /` serves the static landing page. `GET` and `HEAD` are supported; other methods return `405`. Static paths are resolved under `public/`, and unknown or out-of-root paths return `404`.

WebSockets connect at `/ws`. Send a JSON text message shaped like `{"type":"echo","data":"hello"}`; the server replies with the same data and its `instanceId`. Each successful echo increments a SQLite counter; message contents are not stored. Invalid JSON and unsupported message types receive a JSON error. Binary messages close with code `1003`. The server pings clients every 30 seconds and removes peers that stop responding. This is local echo behavior; it does not broadcast between server instances.

SQLite uses Node's built-in `node:sqlite` module (Node.js 24.15 or newer). The default database is `data/<instance-id>.sqlite`, with WAL mode and a five-second busy timeout. Use a separate database file per replica; do not mount one writable file into all four containers. The persisted count is local to its instance and is not cluster-wide state.

## Responsibilities

- Create an HTTP server with Node.js's native `http` module and a clear request handler.
- Route requests, return appropriate status codes, and serve static HTML, CSS, and JavaScript with correct MIME types.
- Read files asynchronously and avoid blocking the event loop for routine I/O.
- Attach a `ws` WebSocket server to the HTTP server and handle upgrade requests.
- Track active connections, heartbeat state, and clean disconnection.
- Integrate SQLite with explicit schema setup, parameterized queries, and controlled write access.
- Log request method, path, status, duration, and server instance without logging secrets or message contents by default.
- Provide a health endpoint and stable instance identification for routing and diagnostics.
- Handle malformed requests, missing files, socket errors, and process shutdown cleanly.
- Prevent static path traversal and restrict serving to an explicit public directory.

## Technologies and concepts

Node.js, JavaScript, native HTTP, `ws`, SQLite, asynchronous file APIs, HTTP methods and status codes, MIME types, WebSocket protocol upgrade, TCP connections, event loops, heartbeats, transactions, prepared statements, structured logging, and graceful shutdown.

## Prerequisite knowledge

Basic JavaScript, promises and events, command-line use, HTTP request/response fundamentals, JSON, and basic SQL. Learn the WebSocket handshake and the difference between a persistent connection and an ordinary request before implementing upgrade handling.

## Dependencies on other modules

The NGINX module depends on the server's agreed HTTP and WebSocket paths, health path, and listening port. Infrastructure depends on a configurable port, instance label, database path, and predictable process signal handling. Deployment depends on documented environment variables and health behavior. Load tests depend on stable routes and message semantics. The server can be built and tested locally before any other module is implemented.

## Implementation plan

1. Define configuration values and request/response behavior, including a health route and a simple instance identity.
2. Build the native HTTP server and verify routing, status codes, and error responses.
3. Add a small static document tree and asynchronous file delivery with a MIME map.
4. Normalize and resolve requested paths against the static root; reject traversal, unsupported methods, and directory escapes.
5. Attach `ws` to the HTTP server and test the upgrade path, message validation, and close behavior.
6. Add connection tracking and ping/pong heartbeat cleanup; ensure dead peers do not remain counted.
7. Decide which data must persist, define a minimal SQLite schema, initialize it safely, and use bound parameters.
8. Add request and lifecycle logging with instance IDs and durations.
9. Add error boundaries and graceful shutdown that stops accepting work, closes WebSockets, and closes the database.
10. Validate behavior locally before containerization.

## Files to create during actual development

Implemented files:

- `package.json` with the `npm start` command.
- `src/server.js` with the native HTTP server, health route, static path handling, WebSocket handling, and request/connection logs.
- `src/database.js` with SQLite initialization and prepared statements for per-instance echo counts.
- `public/index.html` and `public/styles.css` for the landing page.

Potential files for later development:

- `src/routes.js` or equivalent for HTTP routing.
- `src/logger.js` for consistent request and lifecycle logs.
- Browser JavaScript or additional public assets if the demo needs them.
- Server-focused automated tests and test fixtures, once a test framework is selected.

Keep module boundaries proportional to real responsibilities; do not create files solely to match this list.

## Inputs and outputs

Inputs include HTTP requests, static asset paths, WebSocket upgrades and messages, environment configuration, and application data. Outputs include HTTP status/headers/bodies, WebSocket messages and close events, SQLite reads/writes, health responses, and operational logs. Define message formats and persistence requirements before coding; do not assume that a local broadcast reaches clients on other replicas.

## SQLite across multiple instances

SQLite supports concurrent readers but serializes writes. Four processes opening the same database file on a shared Docker volume can contend for the write lock; SQLite is not a multi-writer network database. A local container filesystem gives each replica a separate database, while a shared network-mounted file can add locking and reliability risks. For this project, first choose and document one of these explicit experiments: per-instance database files for isolated telemetry/state, or a single shared volume only for low-write local demonstrations with a single controlled write path and a tested busy timeout. Do not assume either strategy provides cross-instance application state. If shared durable multi-replica writes become a requirement, revisit the storage choice as a future architectural change rather than hiding contention with retries. Use transactions, short write transactions, prepared statements, bounded busy handling, and observe `SQLITE_BUSY` rates. Never keep a transaction open while waiting on a WebSocket client.

## Testing and validation

- Exercise normal, missing, unsupported-method, malformed, and failure HTTP paths; check status and content type.
- Request nested static assets and traversal-shaped paths; verify files outside the public root cannot be read.
- Open multiple WebSockets, exchange messages, close normally, and simulate an unresponsive client to verify heartbeat removal.
- Confirm active counts return to zero after disconnects and shutdown.
- Test SQLite initialization, parameter binding, concurrent reads, controlled concurrent writes, restart persistence, and busy/error handling.
- Verify logs include instance identity and timing without credentials or message bodies.
- Call the health route during normal operation and while dependencies are unavailable; document what “healthy” means.
- Test graceful termination with active HTTP and WebSocket clients.

## Common mistakes and challenges

- Concatenating untrusted URL paths directly into filesystem paths.
- Blocking the event loop with synchronous reads or expensive logging.
- Treating a successful TCP connection as proof that a WebSocket peer is alive.
- Forgetting that each established WebSocket stays attached to one backend.
- Broadcasting only to local clients while implying cluster-wide delivery.
- Opening one SQLite connection per message or leaving transactions open too long.
- Sharing a SQLite file across replicas without understanding write locks and volume semantics.
- Reporting a health check as successful while the process cannot serve requests.
- Logging message content, tokens, or sensitive query strings.
- Failing to close sockets and the database when the process receives a termination signal.

## Acceptance criteria

- HTTP routing and static delivery have documented, repeatable expected outcomes.
- Static path resolution cannot escape the configured public root.
- WebSocket upgrades, message handling, heartbeat, close, and error paths are observable and clean up connections.
- SQLite access is parameterized, bounded, and uses the chosen multi-replica strategy explicitly.
- Health and logs identify the serving instance; shutdown closes resources.
- No cross-instance broadcast guarantee is claimed without an added inter-instance mechanism.

## Implementation checklist

- [x] Agree on port, routes, health semantics, message format, and configuration names.
- [x] Implement the native HTTP server, routes, and health endpoint.
- [x] Add asynchronous, traversal-safe static serving and MIME types.
- [x] Add WebSocket upgrade, connection tracking, heartbeat, and cleanup.
- [x] Decide on separate per-replica SQLite files and write ownership.
- [x] Add schema, prepared queries, and bounded busy handling.
- [ ] Verify SQLite persistence across container restart.
- [x] Add request logging, instance identity, error handling, and graceful shutdown.
- [ ] Inspect shutdown/error logs and verify all server edge cases.
- [x] Document observed smoke behavior and known limits for downstream modules.
