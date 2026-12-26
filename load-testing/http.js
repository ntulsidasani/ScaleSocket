import http from 'k6/http';
import { check, sleep } from 'k6';
import { Counter } from 'k6/metrics';

const backendResponses = new Counter('backend_responses');
const instanceCounters = {
  server1: new Counter('http_backend_server1'),
  server2: new Counter('http_backend_server2'),
  server3: new Counter('http_backend_server3'),
  server4: new Counter('http_backend_server4'),
};
const baseUrl = (__ENV.BASE_URL || 'http://localhost:8080').replace(/\/$/, '');
function instanceIdFrom(headers) {
  const key = Object.keys(headers).find((name) => name.toLowerCase() === 'x-scalesocket-instance');
  return key ? headers[key] : undefined;
}
const profiles = {
  smoke: [{ duration: '10s', target: 1 }],
  ramp: [
    { duration: '30s', target: 5 },
    { duration: '30s', target: 20 },
    { duration: '30s', target: 20 },
    { duration: '30s', target: 0 },
  ],
  comparison: [
    { duration: '10s', target: 5 },
    { duration: '20s', target: 20 },
    { duration: '30s', target: 20 },
    { duration: '10s', target: 0 },
  ],
  sustained: [
    { duration: '1m', target: 25 },
    { duration: '5m', target: 25 },
    { duration: '1m', target: 0 },
  ],
  stress: [
    { duration: '30s', target: 10 },
    { duration: '30s', target: 50 },
    { duration: '30s', target: 100 },
    { duration: '30s', target: 0 },
  ],
  soak: [
    { duration: '1m', target: 10 },
    { duration: '30m', target: 10 },
    { duration: '1m', target: 0 },
  ],
};
const profileName = __ENV.PROFILE || 'smoke';

if (!profiles[profileName]) {
  throw new Error(`Unknown PROFILE '${profileName}'. Choose smoke, ramp, comparison, sustained, stress, or soak.`);
}

export const options = {
  scenarios: {
    http_requests: {
      executor: 'ramping-vus',
      startVUs: 1,
      stages: profiles[profileName],
      gracefulRampDown: '5s',
    },
  },
  thresholds: {
    checks: ['rate>0.99'],
    http_req_failed: ['rate<0.01'],
    http_req_duration: ['p(95)<500'],
  },
};

export default function () {
  const path = __ITER % 5 === 0 ? '/health' : '/';
  const response = http.get(`${baseUrl}${path}`, { tags: { endpoint: path } });
  const instanceId = instanceIdFrom(response.headers);

  if (instanceId) {
    backendResponses.add(1, { instance_id: instanceId });
    instanceCounters[instanceId]?.add(1);
  }

  check(response, {
    'HTTP status is 200': (res) => res.status === 200,
    'response identifies a backend': (res) => Boolean(instanceIdFrom(res.headers)) || path === '/health',
    'health response is healthy': (res) => path !== '/health' || res.json('status') === 'ok',
  });
  sleep(1);
}
