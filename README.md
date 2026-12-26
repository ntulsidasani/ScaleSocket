# ScaleSocket

**Load-balanced WebSocket and static Node.js server**

ScaleSocket is a backend engineering project for serving static files and persistent real-time connections from multiple Node.js instances. The stack uses a native Node.js HTTP server, `ws`, SQLite, Docker Compose, and NGINX, with k6 for experiments and an Azure Linux VM as a deployment target. The server, per-instance SQLite echo counter, Docker Compose stack, and NGINX balancing configurations are implemented; load-test scripts and deployment remain planned.

## Problem statement

A single server process is straightforward to build but can become a capacity and availability limit. ScaleSocket will explore how to run identical server replicas behind a reverse proxy, serve normal HTTP/static requests, and maintain long-lived WebSocket sessions. It will also make visible the trade-offs between connection-aware routing, persistent database writes, constrained VM resources, and cross-instance communication.

## Project objectives

- Build a small server using Node.js's native HTTP module.
- Serve static HTML, CSS, and JavaScript securely.
- Add bidirectional WebSocket communication and connection lifecycle management.
- Persist selected data with SQLite while measuring its multi-process limitations.
- Run four identical containers behind NGINX.
- Compare round-robin and least-connections routing.
- Measure behavior with repeatable HTTP and WebSocket k6 workloads.
- Deploy and monitor the stack on a modest Azure Linux VM.
- Document implementation decisions, measured outcomes, security, and operational trade-offs.

## Planned features

- Static file delivery with MIME types and traversal protection.
- HTTP routes, meaningful status codes, request timing, and a health endpoint.
- WebSocket upgrades, active connection tracking, heartbeat, and disconnect cleanup.
- Unique instance identity to make distribution observable.
- SQLite storage with an explicit data-sharing and write-ownership strategy.
- Four Node.js replicas, a private container network, and an NGINX public entry point.
- Local and Azure deployment workflows, health checks, rollback, and resource monitoring.
- k6 scenarios for ramp-up, sustained load, stress, and comparison runs.

The list describes the intended full system; the initial HTTP, static-serving, WebSocket, and per-instance SQLite slice is implemented so far.

## Technology stack

| Area | Planned technology |
|---|---|
| Runtime and language | Node.js, JavaScript |
| HTTP | Native Node.js `http` module |
| Real time | `ws` library and WebSocket protocol |
| Persistence | SQLite |
| Reverse proxy | NGINX |
| Containers | Docker and Docker Compose |
| Cloud host | Microsoft Azure virtual machine running Linux |
| Performance testing | k6 |
| Source and automation | Git, GitHub, GitHub Actions |
| Operations | Linux and Bash |

## System architecture

```mermaid
flowchart TB
    subgraph Clients
      C[HTTP clients and WebSocket clients]
      K[k6 load generator]
    end
    subgraph Azure[Azure Linux VM boundary for deployment]
      subgraph Docker[Private Docker Compose network]
        N[NGINX reverse proxy and load balancer]
        S1[Node.js container 1]
        S2[Node.js container 2]
        S3[Node.js container 3]
        S4[Node.js container 4]
        V1[(server1 SQLite volume)]
        V2[(server2 SQLite volume)]
        V3[(server3 SQLite volume)]
        V4[(server4 SQLite volume)]
        N --> S1
        N --> S2
        N --> S3
        N --> S4
        S1 -.-> V1
        S2 -.-> V2
        S3 -.-> V3
        S4 -.-> V4
      end
      M[VM and container resource monitoring]
    end
    C --> N
    K --> N
    K -. test metrics and run report .-> M
    G[GitHub Actions CI/CD] -. build, validate, deploy versioned release .-> Azure
```

The diagram shows the current local architecture; it has not yet been run as a container stack. Each replica writes to a separate SQLite volume, so the counters are isolated and are not shared state. A future requirement for reliable shared writes may require revisiting the database design.

NGINX distributes new HTTP requests and WebSocket handshakes to the four containers. An established WebSocket remains attached to the backend selected at upgrade time for its lifetime. NGINX does not migrate it if another instance becomes less busy. A message broadcast to clients connected to different replicas requires an additional inter-instance communication mechanism; local in-process broadcasting alone cannot provide that behavior.

In local development, Compose service names resolve through Docker's private network. NGINX reaches the Node.js containers by service name and container port. The public client-facing port should be NGINX; server ports need not be published to the host. On Azure, the VM is the host boundary and its NSG plus operating-system firewall should expose only required ports.

k6 drives controlled experiments against the front door and captures results. The proposed GitHub Actions workflow will later build/validate and deploy a versioned release using protected credentials. Neither workflow nor cloud resources exist yet.

## HTTP request lifecycle

1. A client sends an HTTP request to the NGINX entry point.
2. NGINX selects one available Node.js backend using the configured policy (round-robin or least-connections).
3. NGINX forwards the request and trusted proxy metadata over the Docker network.
4. The Node.js HTTP handler validates the method and route, then serves an endpoint or asynchronously reads an allowed static file.
5. The server returns a status, headers (including correct content type), and response body.
6. NGINX relays the response to the client; request duration and instance identity support verification and diagnosis.

## WebSocket connection lifecycle

1. A client begins with an HTTP request asking to upgrade to WebSocket.
2. NGINX forwards HTTP/1.1 upgrade headers and selects one backend for that handshake.
3. The Node.js server validates and accepts or rejects the upgrade.
4. After acceptance, the socket stays on that server instance; the server tracks it and exchanges messages bidirectionally.
5. Heartbeat ping/pong detects stale peers. Close/error handling removes connection state and logs the lifecycle.
6. Cross-instance delivery, if required, must be added through an explicit shared communication mechanism; this blueprint does not promise it.

## Repository structure

```text
ScaleSocket/
├── server/
│   ├── src/              # HTTP, WebSocket, and SQLite modules
│   ├── public/           # Static landing page
│   ├── package.json
│   └── README.md
├── nginx/
│   ├── nginx.conf
│   ├── nginx.least-connections.conf
│   ├── proxy.conf
│   └── README.md
├── infrastructure/
│   ├── Dockerfile
│   ├── compose.yaml
│   └── README.md
├── load-testing/
│   └── README.md
├── deployment/
│   └── README.md
├── .dockerignore
├── .gitignore
└── README.md
```

The server, infrastructure, and NGINX modules have initial implementation files. Load testing and deployment remain documentation-only.

## Module responsibilities and dependencies

| Module | Main responsibility | Depends on |
|---|---|---|
| `server/` | HTTP, safe static delivery, WebSockets, health, logging, SQLite, shutdown | None to begin |
| `infrastructure/` | Image, four replicas, Compose network, volumes and limits | Server contract |
| `nginx/` | Proxying, WebSocket upgrades, policy comparison and distribution | Server routes; infrastructure service names/network |
| `load-testing/` | Repeatable HTTP/WS experiments and measured reports | Server behavior, Compose, NGINX |
| `deployment/` | Azure VM operations, security, release, monitoring, rollback | Validated container and proxy stack; benchmark data |

## Recommended development order

1. Build a basic Node.js HTTP server.
2. Implement static file serving.
3. Implement WebSocket communication.
4. Integrate SQLite.
5. Implement logging and health checks.
6. Containerize the application.
7. Run four server instances using Docker Compose.
8. Configure NGINX load balancing.
9. Verify HTTP and WebSocket traffic distribution.
10. Perform local load testing using k6.
11. Deploy the application to Azure.
12. Configure firewall and server security.
13. Implement automated CI/CD.
14. Conduct final performance benchmarks.
15. Document measured results and architectural trade-offs.

## Prerequisite knowledge

Basic JavaScript and Node.js, HTTP and TCP fundamentals, WebSocket connection behavior, SQL basics, Linux shell and permissions, Docker concepts, Git, and introductory cloud networking. Learn each concept as it becomes relevant; the module READMEs include focused prerequisites and validation steps.

## Development roadmap

1. **Server fundamentals:** HTTP routes, static files, safe paths, WebSockets, SQLite decision, logging, health, and shutdown.
2. **Local multi-instance environment:** Docker image, Compose network, four instances, volumes, health checks, and resource limits.
3. **Proxy behavior:** NGINX routing, upgrade headers, round-robin and least-connections experiments, failure behavior.
4. **Measurement:** k6 smoke tests, ramps, sustained runs, stress tests, resource capture, and honest reports.
5. **Cloud operations:** Azure VM, firewall and NSG, secrets, deployment, rollback, monitoring, and cost cleanup.
6. **CI/CD and final study:** automate validated releases, benchmark the chosen environment, and document evidence and trade-offs.

## Performance targets

The project will investigate these reference targets:

- 3,000 concurrent virtual users.
- Five-minute sustained load test.
- Approximately 2,000 requests per second.
- Approximately 600,000 total requests.
- Average latency below 150 ms.
- Minimal request failures.

These are experimental targets, not guaranteed results. The count of virtual users is different from requests per second, and WebSocket users do not map directly to HTTP request throughput. A five-minute period at 2,000 requests per second implies roughly 600,000 requests within that period, but workload definitions and ramp-up must be stated. The resource-constrained VM may not support these targets. Record only actual measurements and include hardware, image revision, test location, workload, latency percentiles, errors, and resource use.

## Testing strategy

- Validate each server behavior with focused functional checks before integrating modules.
- Validate static path security, HTTP status/content types, WebSocket heartbeat and cleanup, SQLite behavior, and graceful shutdown.
- Start four replicas and verify health and instance identity.
- Test both normal HTTP and WebSocket upgrades through NGINX; observe backend distribution and failure handling.
- Run low-load k6 smoke scenarios before ramps, sustained tests, stress runs, or soak runs.
- Capture average, p95 and p99 latency, throughput, failure rate, CPU and memory.
- Repeat comparisons under consistent conditions and disclose generator limits.
- Test deployment health, restart, firewall exposure, and rollback before relying on automation.

## Security considerations

- Resolve static paths under a fixed public root and reject traversal and unintended file types.
- Validate request methods, routes, message sizes, and WebSocket payloads.
- Avoid logging secrets, tokens, or message contents by default.
- Keep secrets out of Git, container images, shell history, and CI logs.
- Expose NGINX only; restrict backend and administrative ports.
- Restrict SSH sources and use key-based access where practical.
- Apply both Azure NSG and Linux firewall rules.
- Run containers with least privilege and set resource bounds.
- Treat forwarded client headers as trusted only when they come from the known proxy.
- Understand SQLite locking and volume behavior before mounting data across replicas.
- Use TLS at the public boundary when the deployment is exposed beyond a controlled test environment.

## Expected project outcomes

- A modular implementation and local reproducible stack.
- Observable HTTP and WebSocket distribution across backend replicas.
- Clear evidence of how long-lived connections affect load balancing.
- A documented SQLite concurrency decision and its measured limitations.
- Repeatable benchmark results with honest resource and workload context.
- A secure deployment runbook, rollback procedure, and CI/CD path.
- An explanation of architectural trade-offs and possible next steps for cross-instance communication or stronger shared persistence.

## Current development status

**Local stack, k6 scenarios, and two initial topology-matrix passes are complete.** The Docker image builds and all four replicas plus NGINX start healthy. HTTP requests reached each backend evenly in a 40-request sample; requests avoided a stopped backend, which recovered after restart. The k6 HTTP and WebSocket smoke profiles pass. Initial and repeat one-server versus four-server matrices, both NGINX policies, varied WebSocket lifetimes, and retained Docker resource samples are recorded under `load-testing/results/`. The repeated timings moved between runs, so higher-load runs and more repetitions are needed before drawing performance conclusions. Initial resource caps, stress/soak profiles, and a CI workflow are now in place. CI has not run in this environment; Azure deployment and broader persistence/shutdown validation remain outstanding.

## Module guides

- [Server module](server/README.md)
- [NGINX module](nginx/README.md)
- [Infrastructure module](infrastructure/README.md)
- [Load-testing module](load-testing/README.md)
- [Deployment module](deployment/README.md)
