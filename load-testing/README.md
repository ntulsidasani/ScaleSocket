# Load-testing module

## Overview and objective

This module defines a repeatable k6 experiment for the HTTP and WebSocket paths. It measures one server versus four replicas and round-robin versus least-connections while recording the exact environment and configuration. The stated numbers are experimental reference targets, not commitments or results.

## Responsibilities

- Install and configure k6 for local runs and, if needed, a separate load generator.
- Model HTTP requests and persistent WebSocket sessions with realistic arrival patterns.
- Ramp virtual users gradually, sustain load, and perform stress and soak tests.
- Capture throughput, average/p95/p99 latency, errors, connection outcomes, CPU, and memory.
- Compare single-server and four-server configurations and both NGINX balancing policies.
- Preserve raw run metadata and summarize only measured results.

## Technologies and concepts

k6, JavaScript test scripting, virtual users (VUs), arrival rate versus VU models, WebSocket lifecycle, latency distributions, percentiles, throughput, error thresholds, resource monitoring, repeatability, and experimental controls.

## Prerequisite knowledge

HTTP and WebSocket basics, shell usage, basic JavaScript, reading latency percentiles, Docker resource inspection, and the difference between concurrent users and requests per second.

## Dependencies on other modules

Requires stable server endpoints, WebSocket message behavior, instance identification, Docker Compose controls, and NGINX policy variants. Deployment provides the eventual Azure environment, but local benchmarking should be established before cloud runs. Results must state server/VM sizing and generator location.

## Implementation plan

1. Define a workload: HTTP mix, WebSocket message cadence, connection duration, payload size, and success criteria.
2. Install a pinned or recorded k6 version and establish a low-load smoke test.
3. Create an HTTP scenario with gradual ramp-up and explicit thresholds.
4. Create a WebSocket scenario that opens, exchanges messages, waits, and closes predictably.
5. Add a five-minute sustained scenario after ramp-up, plus a separate stress test that increases load until a limit appears.
6. Collect k6 output and host/container CPU and memory over the same time interval.
7. Run a single-server baseline, then four-server round-robin and least-connections runs.
8. Keep test duration, payloads, hardware, image version, warm-up, and generator location consistent.
9. Repeat runs and report actual values, variance, and failure causes.
10. Record bottlenecks and trade-offs without treating targets as acceptance guarantees.

## Current scenarios and how to run them

`http.js` alternates ordinary static requests with health checks and records backend counts using the `X-ScaleSocket-Instance` header. `websocket.js` opens a connection, sends one JSON echo, checks the returned payload and instance ID, holds the session open, and closes it. `SESSION_HOLD_MS` accepts one duration or a comma-separated cycle of durations, such as `5000,15000,30000`. Both scripts provide `smoke`, `comparison`, `ramp`, `sustained`, `stress`, and `soak` profiles; smoke is the default. The comparison profile ramps to 20 VUs and holds for 30 seconds. The sustained profile holds 25 VUs for five minutes after ramp-up. Stress increases to 100 VUs over 90 seconds; soak warms to 10 VUs, holds for 30 minutes, then ramps down. These are initial workloads, not workload models for the reference targets. Run stress and soak only after smoke and sustained runs pass and the host has adequate headroom.

Install k6 and record the output of `k6 version`, then run from the repository root:

```sh
k6 run load-testing/http.js
k6 run load-testing/websocket.js
```

Select a profile and target with environment variables:

```sh
PROFILE=ramp BASE_URL=http://localhost:8080 k6 run load-testing/http.js
PROFILE=sustained WS_URL=ws://localhost:8080/ws k6 run load-testing/websocket.js
```

In PowerShell, set the variables with `$env:PROFILE = 'ramp'` and `$env:BASE_URL = 'http://localhost:8080'`, then run `k6 run load-testing/http.js`. Set `WS_URL` for the WebSocket script. For repeatable comparisons, record the k6 version, profile, URL, Compose config, host, and image revision alongside the summary. The scripts enforce correctness, a 1% maximum HTTP failure rate, and initial latency/connection thresholds; revise thresholds only when a workload has an explicit acceptance goal.

If running k6 in Docker Desktop, attach the k6 container to Compose's backend network so it can reach NGINX by its service name. From PowerShell:

```powershell
$loadTestingPath = (Resolve-Path .\load-testing).Path
docker run --rm -i --network scalesocket_backend -v "${loadTestingPath}:/scripts:ro" -e BASE_URL=http://nginx grafana/k6:0.56.0 run /scripts/http.js
docker run --rm -i --network scalesocket_backend -v "${loadTestingPath}:/scripts:ro" -e WS_URL=ws://nginx/ws grafana/k6:0.56.0 run /scripts/websocket.js
```

This pins the runner at k6 `0.56.0`; record a different chosen version if the image is updated. The profile can be selected with `-e PROFILE=comparison` or another profile name. For a WebSocket policy comparison, use the same `SESSION_HOLD_MS` value for each run; 30000 ms matches the 30 second steady portion of the comparison profile.

Run the full local baseline matrix from PowerShell with `./load-testing/compare-topologies.ps1`. It tests one backend, four backends with round-robin, and four with least-connections; each topology gets the same HTTP and varied-lifetime WebSocket profiles. The script temporarily stops unused backends for the single-server case, samples container resources, writes a dated report under `results/`, and restores the four-server round-robin stack. PowerShell 7 in WSL can run the same script with `pwsh ./load-testing/compare-topologies.ps1` when Docker Desktop integration is enabled.

The initial matrix is recorded in [results/topology-comparison-2026-12-24.md](results/topology-comparison-2026-12-24.md), and the repeat plus timing comparison are in [results/topology-comparison-2026-12-24-232020.md](results/topology-comparison-2026-12-24-232020.md). These are two single-run passes per topology at up to 20 VUs, not capacity results. The earlier smoke and policy results remain in [results/smoke-2026-12-24.md](results/smoke-2026-12-24.md) and [results/policy-comparison-2026-12-24.md](results/policy-comparison-2026-12-24.md). Higher-load runs and more repetitions are still required for conclusions.

## Inputs and outputs

Inputs include target URL, scenario parameters, VU/arrival settings, duration, payloads, policy, replica count, and runtime resource limits. Outputs include request/connection counts, throughput, latency distributions, error rates, logs/metrics, and a run report. A test run must identify any generator bottleneck so it is not mistaken for server capacity.

## Reference performance targets

- 3,000 concurrent virtual users.
- Five-minute sustained load.
- Approximately 2,000 requests per second.
- Approximately 600,000 total requests.
- Average latency below 150 ms.
- Minimal request failures.

These are experimental targets and may be incompatible with one another for a particular workload or 1 GB RAM / 2 CPU VM. State the workload and count definition. For example, five minutes at 2,000 requests/second would imply about 600,000 requests during that interval, excluding ramp-up, but open WebSocket VUs are not equivalent to HTTP requests per second. Report only measured results.

## Testing and validation

- Validate scripts with a small local smoke test before high concurrency.
- Check that successful HTTP status and WebSocket message exchange are counted correctly.
- Confirm test teardown closes connections and does not leave stale sessions.
- Run the same scenario repeatedly and compare percentiles and error rates.
- Capture backend instance distribution and CPU/memory for every configuration.
- Separate ramp-up, sustained, stress, and soak outcomes.
- Verify the load generator has spare CPU/network capacity and is not the bottleneck.
- Record actual configuration and results in a concise benchmark table.

## Common mistakes and challenges

- Confusing 3,000 VUs with 3,000 requests per second.
- Comparing policies with different connection lifetimes or warm-up.
- Measuring only average latency and hiding tail latency.
- Running the generator on the same constrained VM and saturating it first.
- Ignoring TLS, logging, database writes, and resource limits that change the workload.
- Claiming k6's VU count represents browser users without modeling browser behavior.
- Counting successful WebSocket upgrades but not message failures or disconnects.
- Overloading a 1 GB VM and interpreting swapping or container OOM kills as an application benchmark.
- Publishing unrepeatable results without commit, configuration, and machine details.

## Acceptance criteria

- HTTP and WebSocket scenarios represent explicit, repeatable workloads.
- Ramp-up, sustained, stress, and (where useful) soak procedures are documented.
- Throughput, average/p95/p99 latency, failures, CPU, and memory are captured.
- Comparisons hold relevant variables constant and include environment details.
- The report contains actual measured results only and labels limitations.

## Implementation checklist

- [x] Define initial workload and success/error semantics.
- [x] Record k6 version and run low-load smoke scenarios.
- [x] Add HTTP and WebSocket test paths.
- [x] Add gradual ramp and five-minute sustained profiles.
- [x] Add separate stress and optional soak profiles.
- [x] Capture latency percentiles, throughput, and failures for low-load smoke runs.
- [x] Retain and summarize CPU and memory samples alongside the initial baseline runs.
- [x] Compare both NGINX policies under the same initial four-replica workload.
- [x] Compare one versus four replicas under the same initial workload.
- [x] Repeat the initial topology matrix and record run-to-run timing variation.
- [ ] Repeat enough times under stable host conditions to estimate meaningful variance.
- [x] Record only observed results, conditions, and trade-offs.
