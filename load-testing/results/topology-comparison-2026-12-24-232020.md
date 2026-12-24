# Topology and NGINX policy comparison

Date: 2026-12-24

- k6 version: 0.56.0 (container)
- Workload: `comparison` profile, up to 20 VUs, 70 seconds per scenario.
- HTTP: static and health requests, one second think time per iteration.
- WebSocket: session hold durations cycle through 5, 15, and 30 seconds.
- Docker CPU and memory are sampled in a loop that waits five seconds between polls; tables report observed mean/peak CPU and peak memory by container.
- Use the results as a local baseline. They do not represent cloud capacity.
- Run one sample per topology; session totals can vary with the three configured WebSocket lifetimes.

## Repeat-run comparison

The original run is in [topology-comparison-2026-12-24.md](topology-comparison-2026-12-24.md). Both runs used the same k6 image, profile, topology order, HTTP workload, and 5/15/30 second WebSocket duration cycle. Each topology was run once in each pass.

| Topology | HTTP avg run 1 → 2 | HTTP p95 run 1 → 2 | WS connect avg run 1 → 2 | WS connect p95 run 1 → 2 |
|---|---:|---:|---:|---:|
| One server | 3.19 → 5.75 ms | 4.98 → 9.24 ms | 3.74 → 5.14 ms | 7.82 → 8.44 ms |
| Four, round-robin | 3.35 → 5.53 ms | 6.05 → 8.59 ms | 3.65 → 5.36 ms | 7.89 → 11.94 ms |
| Four, least-connections | 3.42 → 5.52 ms | 5.55 → 8.26 ms | 3.20 → 4.38 ms | 5.36 → 7.99 ms |

All six repeated runs had zero HTTP failures and 100% checks. Timing moved noticeably between passes, especially HTTP latency. Treat the difference as observed run-to-run variation in this local environment; more repetitions and stable machine conditions are needed before attributing it to topology or proxy policy.

## single-server
Front-door health reported backend `server1`.

### single-server / http

```text

     ✓ HTTP status is 200
     ✓ response identifies a backend
     ✓ health response is healthy

     backend_responses..............: 769     10.889689/s
   ✓ checks.........................: 100.00% 2916 out of 2916
     data_received..................: 541 kB  7.7 kB/s
     data_sent......................: 70 kB   995 B/s
     http_backend_server1...........: 769     10.889689/s
     http_req_blocked...............: avg=56.78µs  min=5.7µs   med=15.6µs  max=5.42ms  p(90)=28.47µs  p(95)=77.84µs 
     http_req_connecting............: avg=21.06µs  min=0s      med=0s      max=1.86ms  p(90)=0s       p(95)=0s      
   ✓ http_req_duration..............: avg=5.75ms   min=1.37ms  med=6.04ms  max=37.7ms  p(90)=8.13ms   p(95)=9.24ms  
       { expected_response:true }...: avg=5.75ms   min=1.37ms  med=6.04ms  max=37.7ms  p(90)=8.13ms   p(95)=9.24ms  
   ✓ http_req_failed................: 0.00%   0 out of 972
     http_req_receiving.............: avg=365.73µs min=106.6µs med=327.5µs max=13.21ms p(90)=511.96µs p(95)=609.17µs
     http_req_sending...............: avg=121.38µs min=16.7µs  med=86.2µs  max=5.12ms  p(90)=209.14µs p(95)=258.48µs
     http_req_tls_handshaking.......: avg=0s       min=0s      med=0s      max=0s      p(90)=0s       p(95)=0s      
     http_req_waiting...............: avg=5.27ms   min=1.18ms  med=5.57ms  max=37.17ms p(90)=7.51ms   p(95)=8.47ms  
     http_reqs......................: 972     13.76434/s
     iteration_duration.............: avg=1s       min=1s      med=1s      max=1.03s   p(90)=1.01s    p(95)=1.01s   
     iterations.....................: 972     13.76434/s
     vus............................: 2       min=1            max=20
     vus_max........................: 20      min=20           max=20

```

| Container | Samples | Mean CPU | Peak CPU | Peak memory |
|---|---:|---:|---:|---:|
| quizzical_johnson | 9 | 8.13% | 12.05% | 18.9 MiB |
| scalesocket-nginx-1 | 9 | 6.04% | 34.05% | 8.8 MiB |
| scalesocket-server1-1 | 9 | 8.60% | 15.71% | 21.0 MiB |

### single-server / websocket

```text

     ✓ server echoes the test payload
     ✓ server identifies the instance
     ✓ WebSocket upgrade succeeds

   ✓ checks...................: 100.00% 190 out of 190
     data_received............: 16 kB   221 B/s
     data_sent................: 16 kB   217 B/s
     iteration_duration.......: avg=15.55s min=5.01s  med=15.02s max=30.03s  p(90)=30.02s p(95)=30.02s
     iterations...............: 56      0.751654/s
     vus......................: 1       min=1          max=20
     vus_max..................: 20      min=20         max=20
     websocket_echo_server1...: 67      0.8993/s
   ✓ websocket_echo_success...: 67      0.8993/s
   ✓ ws_connecting............: avg=5.14ms min=1.95ms med=5.04ms max=18.46ms p(90)=7.68ms p(95)=8.44ms
     ws_msgs_received.........: 67      0.8993/s
     ws_msgs_sent.............: 67      0.8993/s
     ws_session_duration......: avg=15.55s min=5s     med=15.01s max=30.03s  p(90)=30.02s p(95)=30.02s
     ws_sessions..............: 67      0.8993/s

```

| Container | Samples | Mean CPU | Peak CPU | Peak memory |
|---|---:|---:|---:|---:|
| admiring_cori | 9 | 2.41% | 4.23% | 16.9 MiB |
| scalesocket-nginx-1 | 9 | 0.54% | 0.98% | 9.4 MiB |
| scalesocket-server1-1 | 9 | 11.74% | 61.16% | 35.9 MiB |

## four-round-robin
Front-door health reported backend `server4`.

### four-round-robin / http

```text

     ✓ HTTP status is 200
     ✓ response identifies a backend
     ✓ health response is healthy

     backend_responses..............: 770     10.908081/s
   ✓ checks.........................: 100.00% 2919 out of 2919
     data_received..................: 542 kB  7.7 kB/s
     data_sent......................: 70 kB   996 B/s
     http_backend_server1...........: 190     2.691604/s
     http_backend_server2...........: 191     2.705771/s
     http_backend_server3...........: 190     2.691604/s
     http_backend_server4...........: 199     2.819101/s
     http_req_blocked...............: avg=45.54µs  min=5.5µs   med=14.9µs  max=2.68ms  p(90)=26.78µs  p(95)=59.53µs 
     http_req_connecting............: avg=17.74µs  min=0s      med=0s      max=2.2ms   p(90)=0s       p(95)=0s      
   ✓ http_req_duration..............: avg=5.53ms   min=1.21ms  med=5.66ms  max=36.34ms p(90)=7.84ms   p(95)=8.59ms  
       { expected_response:true }...: avg=5.53ms   min=1.21ms  med=5.66ms  max=36.34ms p(90)=7.84ms   p(95)=8.59ms  
   ✓ http_req_failed................: 0.00%   0 out of 973
     http_req_receiving.............: avg=328.42µs min=66.69µs med=313.4µs max=5.6ms   p(90)=482.26µs p(95)=576.5µs 
     http_req_sending...............: avg=105.81µs min=16.1µs  med=77.1µs  max=817.8µs p(90)=198.76µs p(95)=234.88µs
     http_req_tls_handshaking.......: avg=0s       min=0s      med=0s      max=0s      p(90)=0s       p(95)=0s      
     http_req_waiting...............: avg=5.09ms   min=1.07ms  med=5.21ms  max=35.85ms p(90)=7.38ms   p(95)=7.98ms  
     http_reqs......................: 973     13.783847/s
     iteration_duration.............: avg=1s       min=1s      med=1s      max=1.03s   p(90)=1.01s    p(95)=1.01s   
     iterations.....................: 973     13.783847/s
     vus............................: 2       min=1            max=20
     vus_max........................: 20      min=20           max=20

```

| Container | Samples | Mean CPU | Peak CPU | Peak memory |
|---|---:|---:|---:|---:|
| scalesocket-nginx-1 | 9 | 2.43% | 4.21% | 9.3 MiB |
| scalesocket-server1-1 | 9 | 14.12% | 50.11% | 22.1 MiB |
| scalesocket-server2-1 | 9 | 10.78% | 39.64% | 21.1 MiB |
| scalesocket-server3-1 | 9 | 7.70% | 50.47% | 20.1 MiB |
| scalesocket-server4-1 | 9 | 2.20% | 4.17% | 19.1 MiB |
| unruffled_nash | 9 | 8.99% | 14.24% | 19.3 MiB |

### four-round-robin / websocket

```text

     ✓ server echoes the test payload
     ✓ server identifies the instance
     ✓ WebSocket upgrade succeeds

   ✓ checks...................: 100.00% 197 out of 197
     data_received............: 17 kB   229 B/s
     data_sent................: 17 kB   225 B/s
     iteration_duration.......: avg=15.81s min=5s     med=15.01s max=30.03s  p(90)=30.01s p(95)=30.02s 
     iterations...............: 57      0.759993/s
     vus......................: 1       min=1          max=20
     vus_max..................: 20      min=20         max=20
     websocket_echo_server1...: 17      0.226665/s
     websocket_echo_server2...: 16      0.213331/s
     websocket_echo_server3...: 18      0.239998/s
     websocket_echo_server4...: 19      0.253331/s
   ✓ websocket_echo_success...: 70      0.933325/s
   ✓ ws_connecting............: avg=5.36ms min=1.89ms med=4.08ms max=31.58ms p(90)=7.62ms p(95)=11.94ms
     ws_msgs_received.........: 70      0.933325/s
     ws_msgs_sent.............: 70      0.933325/s
     ws_session_duration......: avg=15.8s  min=5s     med=15.01s max=30.03s  p(90)=30.01s p(95)=30.02s 
     ws_sessions..............: 70      0.933325/s

```

| Container | Samples | Mean CPU | Peak CPU | Peak memory |
|---|---:|---:|---:|---:|
| nice_taussig | 10 | 2.73% | 6.15% | 16.9 MiB |
| scalesocket-nginx-1 | 10 | 1.83% | 15.06% | 9.5 MiB |
| scalesocket-server1-1 | 10 | 3.34% | 32.28% | 21.8 MiB |
| scalesocket-server2-1 | 10 | 4.51% | 34.82% | 19.2 MiB |
| scalesocket-server3-1 | 10 | 2.11% | 12.86% | 24.1 MiB |
| scalesocket-server4-1 | 10 | 7.27% | 33.34% | 19.7 MiB |

## four-least-connections
Front-door health reported backend `server4`.

### four-least-connections / http

```text

     ✓ HTTP status is 200
     ✓ response identifies a backend
     ✓ health response is healthy

     backend_responses..............: 769     10.901493/s
   ✓ checks.........................: 100.00% 2916 out of 2916
     data_received..................: 541 kB  7.7 kB/s
     data_sent......................: 70 kB   996 B/s
     http_backend_server1...........: 190     2.693477/s
     http_backend_server2...........: 191     2.707653/s
     http_backend_server3...........: 194     2.750182/s
     http_backend_server4...........: 194     2.750182/s
     http_req_blocked...............: avg=46.33µs  min=5.6µs  med=14.65µs max=3.14ms  p(90)=24.46µs  p(95)=33.32µs 
     http_req_connecting............: avg=20.04µs  min=0s     med=0s      max=2.71ms  p(90)=0s       p(95)=0s      
   ✓ http_req_duration..............: avg=5.52ms   min=1.81ms med=5.68ms  max=30.92ms p(90)=7.37ms   p(95)=8.26ms  
       { expected_response:true }...: avg=5.52ms   min=1.81ms med=5.68ms  max=30.92ms p(90)=7.37ms   p(95)=8.26ms  
   ✓ http_req_failed................: 0.00%   0 out of 972
     http_req_receiving.............: avg=339.84µs min=88.4µs med=314.9µs max=7.22ms  p(90)=489.79µs p(95)=568.78µs
     http_req_sending...............: avg=99.51µs  min=14.8µs med=63.65µs max=989.2µs p(90)=189.97µs p(95)=212.91µs
     http_req_tls_handshaking.......: avg=0s       min=0s     med=0s      max=0s      p(90)=0s       p(95)=0s      
     http_req_waiting...............: avg=5.08ms   min=1.57ms med=5.25ms  max=30.62ms p(90)=6.85ms   p(95)=7.68ms  
     http_reqs......................: 972     13.77926/s
     iteration_duration.............: avg=1s       min=1s     med=1s      max=1.03s   p(90)=1s       p(95)=1.01s   
     iterations.....................: 972     13.77926/s
     vus............................: 2       min=1            max=20
     vus_max........................: 20      min=20           max=20

```

| Container | Samples | Mean CPU | Peak CPU | Peak memory |
|---|---:|---:|---:|---:|
| optimistic_almeida | 9 | 7.71% | 11.45% | 18.6 MiB |
| scalesocket-nginx-1 | 9 | 5.53% | 19.31% | 9.5 MiB |
| scalesocket-server1-1 | 9 | 8.02% | 57.35% | 22.2 MiB |
| scalesocket-server2-1 | 9 | 12.69% | 59.69% | 20.3 MiB |
| scalesocket-server3-1 | 9 | 2.76% | 8.45% | 19.9 MiB |
| scalesocket-server4-1 | 9 | 8.81% | 59.33% | 20.0 MiB |

### four-least-connections / websocket

```text

     ✓ server echoes the test payload
     ✓ server identifies the instance
     ✓ WebSocket upgrade succeeds

   ✓ checks...................: 100.00% 189 out of 189
     data_received............: 16 kB   220 B/s
     data_sent................: 16 kB   217 B/s
     iteration_duration.......: avg=15.74s min=5.01s  med=15.01s max=30.03s  p(90)=30.02s p(95)=30.02s
     iterations...............: 55      0.738239/s
     vus......................: 2       min=1          max=20
     vus_max..................: 20      min=20         max=20
     websocket_echo_server1...: 16      0.21476/s
     websocket_echo_server2...: 17      0.228183/s
     websocket_echo_server3...: 18      0.241606/s
     websocket_echo_server4...: 16      0.21476/s
   ✓ websocket_echo_success...: 67      0.89931/s
   ✓ ws_connecting............: avg=4.38ms min=1.54ms med=4.26ms max=14.79ms p(90)=5.88ms p(95)=7.99ms
     ws_msgs_received.........: 67      0.89931/s
     ws_msgs_sent.............: 67      0.89931/s
     ws_session_duration......: avg=15.74s min=5s     med=15.01s max=30.03s  p(90)=30.02s p(95)=30.02s
     ws_sessions..............: 67      0.89931/s

```

| Container | Samples | Mean CPU | Peak CPU | Peak memory |
|---|---:|---:|---:|---:|
| scalesocket-nginx-1 | 9 | 1.35% | 9.20% | 13.2 MiB |
| scalesocket-server1-1 | 9 | 3.10% | 25.96% | 34.3 MiB |
| scalesocket-server2-1 | 9 | 2.72% | 21.37% | 31.7 MiB |
| scalesocket-server3-1 | 9 | 2.77% | 22.74% | 32.0 MiB |
| scalesocket-server4-1 | 9 | 0.05% | 0.37% | 20.3 MiB |
| trusting_lumiere | 9 | 3.14% | 6.45% | 17.0 MiB |

