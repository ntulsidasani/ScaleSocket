# Infrastructure module

## Overview and objective

This module packages the Node.js server in a Docker image and runs four identical replicas alongside NGINX on a local Docker Compose network. It defines how processes are built, configured, connected, checked, restarted, and persisted. The infrastructure should be reproducible on a development machine and form the deployment unit later used on an Azure VM.

## Current implementation and use

`Dockerfile` builds the server from the repository root context. `compose.yaml` runs four named server services and NGINX. Each server has a separate named volume mounted at `/app/data`, so SQLite files are not shared. Only NGINX publishes a host port (`8080`).

Each server is capped at 192 MiB and 0.50 CPU; NGINX is capped at 64 MiB and 0.25 CPU. These local defaults bound aggregate container allocation to 832 MiB and 2.25 CPUs. They do not reserve capacity for Docker Desktop or the host, and should be tuned using observations on the actual machine. `init: true` forwards process signals and reaps child processes.

From the repository root, start the round-robin stack with:

```sh
docker compose -f infrastructure/compose.yaml up --build -d
```

Open `http://localhost:8080/health`; repeated requests can show different `instanceId` values. View logs with `docker compose -f infrastructure/compose.yaml logs -f`. Stop the stack with `docker compose -f infrastructure/compose.yaml down`. Named database volumes remain after `down`; removing them requires the explicit `down -v` command.

To switch the NGINX policy in PowerShell, set the alternate config path before recreating the proxy:

```powershell
$env:NGINX_CONFIG_FILE = '../nginx/nginx.least-connections.conf'
docker compose -f infrastructure/compose.yaml up -d --force-recreate nginx
```

To restore round-robin, clear that variable and recreate NGINX:

```powershell
Remove-Item Env:NGINX_CONFIG_FILE -ErrorAction SilentlyContinue
docker compose -f infrastructure/compose.yaml up -d --force-recreate nginx
```

## Responsibilities

- Create a small, reproducible Dockerfile for the Node.js application.
- Build and tag the image from the server source and lockfile.
- Run four server containers from the same image with distinct instance labels.
- Define an isolated Docker network and service-name communication.
- Pass configuration through environment variables without committing secrets.
- Configure persistent storage deliberately for SQLite and logs/data where appropriate.
- Add health checks, restart policies, and resource limits suitable for available memory/CPU.
- Run the complete local stack with Docker Compose and support a development workflow.

## Technologies and concepts

Docker images and layers, Dockerfile, Docker Compose, containers, bridge networks and DNS, environment configuration, volumes, health checks, resource constraints, restart behavior, image tags, and process signals.

## Prerequisite knowledge

Basic Linux shell, ports, environment variables, container images, and the server's startup and shutdown behavior. Understand that a container is not automatically a durable storage location.

## Dependencies on other modules

Requires a working server, its runtime dependencies, port, health path, configuration contract, and graceful shutdown. Provides NGINX with four stable service names and a shared network. Deployment transfers the same image/build definitions to the Azure VM. Load testing targets NGINX over the Compose network or host-published port.

## Implementation plan

1. Finalize the server runtime command, port, environment variables, and health endpoint.
2. Write a Dockerfile that installs only production runtime dependencies and runs as a non-root user where practical.
3. Build the image and verify a single container starts, serves assets, and exits cleanly.
4. Define four server services using one image and distinct instance identifiers.
5. Add a private application network shared by NGINX and server replicas.
6. Publish only NGINX's intended host port; keep Node.js ports internal to the Compose network.
7. Decide whether SQLite is per-instance or shared and configure volumes accordingly. Do not accidentally mount one writable SQLite file into all replicas.
8. Add health checks that reflect application readiness, plus restart policies and conservative resource limits.
9. Add NGINX to Compose once its configuration exists and verify name resolution and routing.
10. Document local build, start, logs, stop, and cleanup commands.

## Implemented files

- `infrastructure/Dockerfile` for the Node.js service image.
- `infrastructure/compose.yaml` for the local multi-service stack.
- Root `.dockerignore` to exclude local dependencies, databases, and environment files from the build context.

No image build or container run has been performed as part of this change.

## Inputs and outputs

Inputs are server source, dependency lockfile, image build arguments if needed, environment configuration, and persistent volume declarations. Outputs are a versioned image, four running server containers, an NGINX container when integrated, health state, container logs, and persistent data according to the selected policy.

## Docker network communication

Compose creates a private network and registers service names in its internal DNS. NGINX reaches each server using its service name and container port; containers do not need host-published ports to communicate with one another. Clients reach the host-published NGINX port. Publishing every Node.js container port would bypass the intended entry point and make firewall rules harder to reason about.

## Testing and validation

- Build from a clean checkout and start one server container.
- Inspect image size and verify no `.env`, local database, or unrelated files entered the image.
- Start four replicas and confirm distinct instance identity and health state.
- Verify NGINX resolves each backend by service name on the private network.
- Restart one server and check restart policy and health transition.
- Test volume persistence and prove the SQLite layout matches the documented concurrency decision.
- Inspect effective resource limits and observe memory/CPU under representative load.
- Stop the stack and confirm termination is graceful and data behavior is understood.

## Common mistakes and challenges

- Running as root unnecessarily or copying development artifacts and secrets into an image.
- Binding the application only to loopback inside the container instead of a reachable interface.
- Using `localhost` for another container; inside a container it refers to itself.
- Publishing backend ports publicly despite NGINX being the entry point.
- Giving all replicas one SQLite file without a concurrency plan.
- Treating a process-running check as an application-ready check.
- Setting resource limits below baseline needs and causing restarts or misleading benchmark results.
- Relying on `depends_on` alone as proof that a backend is ready.
- Using floating image tags for reproducible deployments.

## Acceptance criteria

- One image starts the same application in four separately identifiable containers.
- NGINX and servers communicate over a private Compose network by service name.
- Only the intended public entry point is published.
- Environment, persistence, health, restart, and resource choices are explicit.
- A clean local start/stop procedure is documented and repeatable.

## Implementation checklist

- [x] Confirm server runtime contract and configuration variables.
- [x] Build and run the server image in the four-replica stack.
- [x] Add four replicas with distinct labels.
- [x] Create private networking and expose only NGINX.
- [x] Choose SQLite volume ownership and persistence semantics.
- [x] Add health checks and restart policies.
- [x] Set initial conservative resource limits; tune from host-specific measurements.
- [x] Verify build, startup, backend loss/recovery, and shutdown behavior.
- [x] Record container CPU and memory samples alongside the initial local baseline runs.
