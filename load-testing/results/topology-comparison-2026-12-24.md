# Topology and NGINX policy comparison

Date: 2026-12-24

- k6 version: 0.56.0 (container)
- Workload: `comparison` profile, up to 20 VUs, 70 seconds per scenario.
- HTTP: static and health requests, one second think time per iteration.
- WebSocket: session hold durations cycle through 5, 15, and 30 seconds.
- Docker CPU and memory are sampled every five seconds for each scenario; tables report mean/peak CPU and peak memory by container.
- Use the results as a local baseline. They do not represent cloud capacity.

## Summary

| Topology | HTTP requests | HTTP duration avg / p95 | WebSocket sessions | WebSocket connection p95 |
|---|---:|---:|---:|---:|
| One server | 975 | 3.19 / 4.98 ms | 69 | 7.82 ms |
| Four, round-robin | 975 | 3.35 / 6.05 ms | 69 | 7.89 ms |
| Four, least-connections | 975 | 3.42 / 5.55 ms | 66 | 5.36 ms |

All HTTP runs had zero failed requests and all recorded checks passed. All WebSocket checks passed. The four-server HTTP requests reached all four backends; WebSocket echoes were distributed across the active backend(s). Session counts differ because lifetimes cycle through 5, 15, and 30 seconds and each topology was run once.

At this workload, four replicas did not improve the measured HTTP average or p95 latency. Least-connections had a lower WebSocket connection p95 in this single run, but the sample is too small to claim an advantage. Repeat runs and higher controlled concurrency are needed before choosing a policy or estimating capacity.

## single-server
Front-door health reported backend `server1`.

### single-server / http

```text

     ? HTTP status is 200
     ? response identifies a backend
     ? health response is healthy

     backend_responses..............: 772     10.974033/s
   ? checks.........................: 100.00% 2925 out of 2925
     data_received..................: 543 kB  7.7 kB/s
     data_sent......................: 70 kB   1.0 kB/s
     http_backend_server1...........: 772     10.974033/s
     http_req_blocked...............: avg=36.29µs  min=5µs      med=9.4µs   max=3.45ms  p(90)=21.56µs  p(95)=33.84µs 
     http_req_connecting............: avg=14.33µs  min=0s       med=0s      max=1.92ms  p(90)=0s       p(95)=0s      
   ? http_req_duration..............: avg=3.19ms   min=1.06ms   med=2.99ms  max=26.8ms  p(90)=4.26ms   p(95)=4.98ms  
       { expected_response:true }...: avg=3.19ms   min=1.06ms   med=2.99ms  max=26.8ms  p(90)=4.26ms   p(95)=4.98ms  
   ? http_req_failed................: 0.00%   0 out of 975
     http_req_receiving.............: avg=221.65µs min=65.4µs   med=198.6µs max=1.47ms  p(90)=320.12µs p(95)=380.97µs
     http_req_sending...............: avg=77.19µs  min=13µs     med=33.9µs  max=21.04ms p(90)=109.42µs p(95)=149.84µs
     http_req_tls_handshaking.......: avg=0s       min=0s       med=0s      max=0s      p(90)=0s       p(95)=0s      
     http_req_waiting...............: avg=2.89ms   min=904.59µs med=2.75ms  max=26.57ms p(90)=3.94ms   p(95)=4.71ms  
     http_reqs......................: 975     13.859692/s
     iteration_duration.............: avg=1s       min=1s       med=1s      max=1.02s   p(90)=1s       p(95)=1s      
     iterations.....................: 975     13.859692/s
     vus............................: 1       min=1            max=20
     vus_max........................: 20      min=20           max=20

```

| Container | Samples | Mean CPU | Peak CPU | Peak memory |
|---|---:|---:|---:|---:|
| scalesocket-nginx-1 | 10 | 2.79% | 8.31% | 9.0 MiB |
| scalesocket-server1-1 | 10 | 6.61% | 31.15% | 24.8 MiB |
| trusting_euler | 10 | 3.82% | 5.35% | 18.4 MiB |

### single-server / websocket

```text

     ? server echoes the test payload
     ? server identifies the instance
     ? WebSocket upgrade succeeds

   ? checks...................: 100.00% 192 out of 192
     data_received............: 17 kB   227 B/s
     data_sent................: 17 kB   223 B/s
     iteration_duration.......: avg=15.38s min=5s     med=15.01s max=30.02s  p(90)=30.01s p(95)=30.01s
     iterations...............: 54      0.724815/s
     vus......................: 2       min=1          max=20
     vus_max..................: 20      min=20         max=20
     websocket_echo_server1...: 69      0.926152/s
   ? websocket_echo_success...: 69      0.926152/s
   ? ws_connecting............: avg=3.74ms min=1.27ms med=2.38ms max=40.32ms p(90)=4.81ms p(95)=7.82ms
     ws_msgs_received.........: 69      0.926152/s
     ws_msgs_sent.............: 69      0.926152/s
     ws_session_duration......: avg=15.38s min=5s     med=15.01s max=30.02s  p(90)=30.01s p(95)=30.01s
     ws_sessions..............: 69      0.926152/s

```

| Container | Samples | Mean CPU | Peak CPU | Peak memory |
|---|---:|---:|---:|---:|
| intelligent_swanson | 10 | 1.65% | 2.24% | 16.8 MiB |
| scalesocket-nginx-1 | 10 | 1.40% | 11.51% | 9.2 MiB |
| scalesocket-server1-1 | 10 | 4.97% | 27.33% | 26.9 MiB |

## four-round-robin
Front-door health reported backend `server4`.

### four-round-robin / http

```text

     ? HTTP status is 200
     ? response identifies a backend
     ? health response is healthy

     backend_responses..............: 772     10.970931/s
   ? checks.........................: 100.00% 2925 out of 2925
     data_received..................: 543 kB  7.7 kB/s
     data_sent......................: 70 kB   1.0 kB/s
     http_backend_server1...........: 190     2.7001/s
     http_backend_server2...........: 192     2.728522/s
     http_backend_server3...........: 194     2.756944/s
     http_backend_server4...........: 196     2.785366/s
     http_req_blocked...............: avg=29.54µs  min=4.89µs med=9.4µs   max=3.14ms  p(90)=19.09µs  p(95)=29.6µs  
     http_req_connecting............: avg=13.16µs  min=0s     med=0s      max=3.04ms  p(90)=0s       p(95)=0s      
   ? http_req_duration..............: avg=3.35ms   min=1.15ms med=3.18ms  max=11.39ms p(90)=4.74ms   p(95)=6.05ms  
       { expected_response:true }...: avg=3.35ms   min=1.15ms med=3.18ms  max=11.39ms p(90)=4.74ms   p(95)=6.05ms  
   ? http_req_failed................: 0.00%   0 out of 975
     http_req_receiving.............: avg=218.59µs min=84µs   med=198.7µs max=1.44ms  p(90)=319.68µs p(95)=369.93µs
     http_req_sending...............: avg=59.81µs  min=14.7µs med=41.4µs  max=505.9µs p(90)=112.6µs  p(95)=142.73µs
     http_req_tls_handshaking.......: avg=0s       min=0s     med=0s      max=0s      p(90)=0s       p(95)=0s      
     http_req_waiting...............: avg=3.07ms   min=979µs  med=2.9ms   max=11.21ms p(90)=4.38ms   p(95)=5.63ms  
     http_reqs......................: 975     13.855774/s
     iteration_duration.............: avg=1s       min=1s     med=1s      max=1.01s   p(90)=1s       p(95)=1s      
     iterations.....................: 975     13.855774/s
     vus............................: 1       min=1            max=20
     vus_max........................: 20      min=20           max=20

```

| Container | Samples | Mean CPU | Peak CPU | Peak memory |
|---|---:|---:|---:|---:|
| busy_hoover | 10 | 4.28% | 6.04% | 19.2 MiB |
| scalesocket-nginx-1 | 10 | 2.21% | 9.32% | 9.4 MiB |
| scalesocket-server1-1 | 10 | 9.65% | 34.69% | 40.9 MiB |
| scalesocket-server2-1 | 10 | 9.79% | 56.27% | 19.5 MiB |
| scalesocket-server3-1 | 10 | 1.23% | 1.72% | 19.3 MiB |
| scalesocket-server4-1 | 10 | 5.20% | 41.39% | 19.4 MiB |

### four-round-robin / websocket

```text

     ? server echoes the test payload
     ? server identifies the instance
     ? WebSocket upgrade succeeds

   ? checks...................: 100.00% 192 out of 192
     data_received............: 17 kB   226 B/s
     data_sent................: 17 kB   222 B/s
     iteration_duration.......: avg=15.66s min=5s     med=15.01s max=30.01s  p(90)=30.01s p(95)=30.01s
     iterations...............: 54      0.719989/s
     vus......................: 1       min=1          max=20
     vus_max..................: 20      min=20         max=20
     websocket_echo_server1...: 18      0.239996/s
     websocket_echo_server2...: 18      0.239996/s
     websocket_echo_server3...: 16      0.21333/s
     websocket_echo_server4...: 17      0.226663/s
   ? websocket_echo_success...: 69      0.919986/s
   ? ws_connecting............: avg=3.65ms min=1.61ms med=2.9ms  max=25.87ms p(90)=5.27ms p(95)=7.89ms
     ws_msgs_received.........: 69      0.919986/s
     ws_msgs_sent.............: 69      0.919986/s
     ws_session_duration......: avg=15.66s min=5s     med=15.01s max=30.01s  p(90)=30.01s p(95)=30.01s
     ws_sessions..............: 69      0.919986/s

```

| Container | Samples | Mean CPU | Peak CPU | Peak memory |
|---|---:|---:|---:|---:|
| modest_mccarthy | 10 | 1.70% | 5.04% | 16.8 MiB |
| scalesocket-nginx-1 | 10 | 0.37% | 2.88% | 9.5 MiB |
| scalesocket-server1-1 | 10 | 4.14% | 28.05% | 27.8 MiB |
| scalesocket-server2-1 | 10 | 2.92% | 28.53% | 35.6 MiB |
| scalesocket-server3-1 | 10 | 1.90% | 9.79% | 23.7 MiB |
| scalesocket-server4-1 | 10 | 2.91% | 29.05% | 19.7 MiB |

## four-least-connections
Front-door health reported backend `server4`.

### four-least-connections / http

```text

     ? HTTP status is 200
     ? response identifies a backend
     ? health response is healthy

     backend_responses..............: 772     10.968501/s
   ? checks.........................: 100.00% 2925 out of 2925
     data_received..................: 543 kB  7.7 kB/s
     data_sent......................: 70 kB   1.0 kB/s
     http_backend_server1...........: 189     2.685294/s
     http_backend_server2...........: 195     2.770541/s
     http_backend_server3...........: 193     2.742125/s
     http_backend_server4...........: 195     2.770541/s
     http_req_blocked...............: avg=29.54µs  min=4.7µs  med=9.29µs  max=2.73ms  p(90)=18.38µs  p(95)=27.3µs  
     http_req_connecting............: avg=12.04µs  min=0s     med=0s      max=1.02ms  p(90)=0s       p(95)=0s      
   ? http_req_duration..............: avg=3.42ms   min=1.19ms med=3.24ms  max=18.15ms p(90)=4.82ms   p(95)=5.55ms  
       { expected_response:true }...: avg=3.42ms   min=1.19ms med=3.24ms  max=18.15ms p(90)=4.82ms   p(95)=5.55ms  
   ? http_req_failed................: 0.00%   0 out of 975
     http_req_receiving.............: avg=218.33µs min=86.3µs med=198.7µs max=1.92ms  p(90)=304.32µs p(95)=352.17µs
     http_req_sending...............: avg=54.16µs  min=14.1µs med=35.29µs max=837.3µs p(90)=108.16µs p(95)=126.08µs
     http_req_tls_handshaking.......: avg=0s       min=0s     med=0s      max=0s      p(90)=0s       p(95)=0s      
     http_req_waiting...............: avg=3.14ms   min=977µs  med=3ms     max=17.89ms p(90)=4.5ms    p(95)=5.26ms  
     http_reqs......................: 975     13.852705/s
     iteration_duration.............: avg=1s       min=1s     med=1s      max=1.01s   p(90)=1s       p(95)=1s      
     iterations.....................: 975     13.852705/s
     vus............................: 1       min=1            max=20
     vus_max........................: 20      min=20           max=20

```

| Container | Samples | Mean CPU | Peak CPU | Peak memory |
|---|---:|---:|---:|---:|
| ecstatic_rosalind | 9 | 4.62% | 7.16% | 18.9 MiB |
| scalesocket-nginx-1 | 10 | 2.96% | 10.38% | 9.2 MiB |
| scalesocket-server1-1 | 10 | 6.13% | 31.23% | 32.4 MiB |
| scalesocket-server2-1 | 10 | 4.02% | 26.69% | 23.4 MiB |
| scalesocket-server3-1 | 10 | 1.53% | 6.99% | 23.3 MiB |
| scalesocket-server4-1 | 10 | 4.26% | 33.91% | 20.2 MiB |

### four-least-connections / websocket

```text

     ? server echoes the test payload
     ? server identifies the instance
     ? WebSocket upgrade succeeds

   ? checks...................: 100.00% 187 out of 187
     data_received............: 16 kB   216 B/s
     data_sent................: 16 kB   213 B/s
     iteration_duration.......: avg=16.46s min=5s     med=15.01s max=30.02s  p(90)=30.01s p(95)=30.01s
     iterations...............: 55      0.733313/s
     vus......................: 1       min=1          max=20
     vus_max..................: 20      min=20         max=20
     websocket_echo_server1...: 16      0.213327/s
     websocket_echo_server2...: 17      0.22666/s
     websocket_echo_server3...: 16      0.213327/s
     websocket_echo_server4...: 17      0.22666/s
   ? websocket_echo_success...: 66      0.879975/s
   ? ws_connecting............: avg=3.2ms  min=1.51ms med=2.58ms max=23.82ms p(90)=4.53ms p(95)=5.36ms
     ws_msgs_received.........: 66      0.879975/s
     ws_msgs_sent.............: 66      0.879975/s
     ws_session_duration......: avg=16.46s min=5s     med=15.01s max=30.02s  p(90)=30.01s p(95)=30.01s
     ws_sessions..............: 66      0.879975/s

```

| Container | Samples | Mean CPU | Peak CPU | Peak memory |
|---|---:|---:|---:|---:|
| optimistic_lamarr | 10 | 1.80% | 3.83% | 16.2 MiB |
| scalesocket-nginx-1 | 10 | 1.62% | 8.65% | 9.5 MiB |
| scalesocket-server1-1 | 10 | 3.55% | 35.44% | 18.8 MiB |
| scalesocket-server2-1 | 10 | 3.25% | 32.40% | 20.5 MiB |
| scalesocket-server3-1 | 10 | 3.10% | 30.20% | 20.4 MiB |
| scalesocket-server4-1 | 10 | 2.79% | 27.38% | 20.4 MiB |

