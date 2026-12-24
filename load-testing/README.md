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

## Files to create during actual development

- `load-testing/http.js` and `load-testing/websocket.js` for focused scenarios, or one script if the scenarios remain clearly separated.
- Optional parameter files and shell commands for repeatability.
- `load-testing/results/` only when actual result files exist; do not commit large raw telemetry unnecessarily.
- A benchmark report with date, revision, environment, commands, and measured results.

No scripts or fabricated result files are created in this phase.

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

- [ ] Define workload and success/error semantics.
- [ ] Record k6 version and create low-load smoke scenarios.
- [ ] Add HTTP and WebSocket test paths.
- [ ] Add gradual ramp and five-minute sustained run.
- [ ] Add separate stress and optional soak runs.
- [ ] Capture percentiles, throughput, failures, CPU, and memory.
- [ ] Compare one/four replicas and both NGINX policies consistently.
- [ ] Record only observed results, conditions, and trade-offs.
