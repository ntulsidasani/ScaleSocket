# Initial NGINX policy comparison

Date: 2026-12-24

## Conditions

- Four healthy server replicas behind NGINX.
- k6 `0.56.0` container on `scalesocket_backend`.
- One 70-second `comparison` profile run per policy, with up to 20 VUs.
- HTTP: one request per second per VU, alternating static and health paths.
- WebSocket: one echo per connection; every session held for 30 seconds.
- Both runs used the same scripts and thresholds. Round-robin ran first, then least-connections.
- `docker stats --no-stream` sampled container CPU and memory approximately every five seconds during each run, but the temporary sample files were not retained. No resource comparison is claimed here.

## HTTP results

| Policy | Requests | Checks | Failed | Throughput | Duration average | Duration p95 | Static responses by backend |
|---|---:|---:|---:|---:|---:|---:|---|
| Round-robin | 974 | 2922/2922 | 0 | 13.83 req/s | 3.62 ms | 5.70 ms | 198 / 189 / 190 / 194 |
| Least-connections | 974 | 2922/2922 | 0 | 13.85 req/s | 3.40 ms | 5.23 ms | 203 / 186 / 189 / 193 |

Backend counts are ordered server1 through server4. Health requests are not included in those counts because the health endpoint does not return the instance response header.

## WebSocket results

| Policy | Sessions and echoes | Checks | `ws_connecting` average | `ws_connecting` p95 | Echoes by backend |
|---|---:|---:|---:|---:|---|
| Round-robin | 44 | 114/114 | 3.05 ms | 4.93 ms | 11 / 11 / 11 / 11 |
| Least-connections | 44 | 114/114 | 3.78 ms | 5.41 ms | 11 / 11 / 12 / 10 |

All WebSocket sessions lasted about 30 seconds (p95 30.01 seconds for both policies). The near-identical distribution is expected for this small workload because all sessions had equal lifetimes. These single runs do not establish a performance winner or support a capacity claim. Repeat the comparison with varied session lifetimes and retain resource samples before drawing operational conclusions.
