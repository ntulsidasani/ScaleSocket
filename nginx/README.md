# NGINX module

## Overview and objective

This module places NGINX in front of four identical Node.js containers. NGINX accepts client HTTP and WebSocket traffic, chooses a backend for each new request or connection, forwards the required headers, and provides a stable public entry point. The configuration supports a round-robin baseline and a least-connections comparison.

## Current implementation

`nginx.conf` uses NGINX's default round-robin policy. `nginx.least-connections.conf` adds `least_conn` to the same four backends. Both include `proxy.conf`, which forwards HTTP and WebSocket traffic to port 3000 and sets a one-hour read timeout for persistent connections. Docker's embedded DNS resolver refreshes backend addresses; the Compose stack pins NGINX to 1.28.0, which supports open-source upstream `resolve` configuration.

The stack publishes NGINX at `http://localhost:8080`; Node.js service ports stay private to the backend network. Static responses include `X-ScaleSocket-Instance`, while `/health` and `/stats` include `instanceId`. Balancing differences still need to be measured under controlled workloads.

## Responsibilities

- Define an upstream containing the four resolvable Node.js service names and ports.
- Route HTTP traffic and WebSocket upgrade requests to healthy/reachable backends.
- Configure round-robin as the default upstream behavior and `least_conn` as a comparison.
- Preserve useful host, forwarding, and scheme information in proxy headers.
- Set connection and read timeouts appropriate to ordinary HTTP and long-lived sockets.
- Define behavior when a backend fails and validate actual traffic distribution.

## Technologies and concepts

NGINX, reverse proxying, upstream groups, round-robin, least-connections, HTTP/1.1 upgrade headers, connection lifecycle, proxy timeouts, DNS/service discovery, access logs, and failure detection.

## Prerequisite knowledge

Basic HTTP and TCP, headers, ports, Docker service-name DNS, configuration syntax, and the difference between request balancing and balancing an established connection.

## Dependencies on other modules

Depends on the server's listening port, HTTP and WebSocket paths, and health behavior. Depends on infrastructure for stable service names, a shared Docker network, and container reachability. Load testing uses NGINX as the front door and compares balancing policies. Deployment exposes only the intended NGINX port through the VM firewall.

## Implementation plan

1. Confirm backend service names, port, health route, WebSocket path, and public listener.
2. Create an upstream with four Node.js backends using Docker DNS names.
3. Start with NGINX's default round-robin distribution and proxy ordinary HTTP requests.
4. Forward `Host`, `X-Real-IP`, `X-Forwarded-For`, and `X-Forwarded-Proto` appropriately.
5. Configure HTTP/1.1 and `Upgrade`/`Connection` forwarding for WebSocket requests.
6. Choose separate or clearly documented timeout behavior for HTTP and long-lived WebSockets.
7. Add a least-connections variant and state the comparison method.
8. Validate configuration syntax before reload and inspect NGINX plus backend logs.
9. Generate enough short requests to observe distribution, then open long-lived sockets and observe placement.
10. Stop one backend and confirm new traffic can use remaining instances; record recovery behavior.

## Files to create during actual development

- `nginx/nginx.conf` or a main config plus an included site configuration.
- Optional focused configuration files for HTTP/WebSocket locations or policy comparison, if they remain clear and testable.
- A short verification script or documented commands only if useful; no config or script is created in this documentation phase.

## Inputs and outputs

Inputs are client HTTP requests and WebSocket upgrade requests, backend service discovery, and the selected balancing policy. Outputs are proxied requests, responses, upgraded persistent connections, and NGINX access/error logs. A backend instance identifier in a safe diagnostic response or log makes distribution visible.

## How least-connections helps with WebSockets

Round-robin selects the next backend for each new connection without considering how many connections are already open. A WebSocket can remain open for a long time, so equal numbers of new connections can still produce uneven active connection counts when lifetimes differ. `least_conn` chooses the backend with fewer active connections and can reduce that imbalance for long-lived sessions. It does not migrate an established WebSocket, guarantee equal CPU or message work, or make messages cluster-wide. HTTP keep-alive and request behavior also affect what is counted; measure the actual workload and NGINX version/configuration rather than assuming the policy wins.

## Testing and validation

- Run NGINX configuration syntax validation before starting or reloading.
- Send repeated requests through NGINX and collect instance IDs from responses/logs; compare counts over a sufficiently large sample.
- Repeat with round-robin and least-connections under identical conditions.
- Establish WebSockets and keep them open; inspect active connections per backend.
- Verify upgrade headers and bidirectional messages through the proxy.
- Test slow clients, idle sockets, abrupt disconnects, and timeout behavior.
- Stop a backend, confirm new requests avoid it after failure detection, and observe already-open sockets.
- Confirm client IP forwarding is interpreted safely by the application and logs.

## Common mistakes and challenges

- Omitting `Upgrade` and `Connection` handling or proxying without HTTP/1.1.
- Using host loopback addresses instead of Docker service DNS names.
- Setting a short read timeout that silently disconnects valid WebSockets.
- Assuming WebSocket connections can move to another backend after upgrade.
- Claiming equal traffic from a small sample or from connection counts alone.
- Confusing health checks with passive failure handling; NGINX open-source upstream behavior depends on configuration/version and active health checking may require another edition or mechanism.
- Trusting forwarded client IP headers from arbitrary public clients without a trusted proxy boundary.
- Exposing backend ports publicly when only NGINX should be reachable.

## Acceptance criteria

- Four named backend targets are reachable through the upstream.
- HTTP requests and WebSocket upgrades succeed through NGINX with required headers.
- Round-robin and least-connections can be compared under repeatable conditions.
- Timeouts and failed-backend behavior are explicit and verified.
- Distribution claims are supported by actual instance observations.

## Implementation checklist

- [x] Align upstream names, port, routes, and health path with server and Compose plans.
- [x] Configure baseline round-robin upstream and HTTP proxying.
- [x] Add WebSocket upgrade and forwarding headers.
- [x] Set and document HTTP and WebSocket timeout values.
- [x] Add least-connections comparison configuration.
- [x] Validate both configs and observe four-way round-robin distribution.
- [ ] Inspect logs during backend loss and reconnect behavior.
- [x] Record initial policy results under a controlled 20-VU load; repeat with varied WebSocket lifetimes before drawing conclusions.
