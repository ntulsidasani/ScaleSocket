import ws from 'k6/ws';
import { check } from 'k6';
import { Counter } from 'k6/metrics';

const successfulEchoes = new Counter('websocket_echo_success');
const instanceCounters = {
  server1: new Counter('websocket_echo_server1'),
  server2: new Counter('websocket_echo_server2'),
  server3: new Counter('websocket_echo_server3'),
  server4: new Counter('websocket_echo_server4'),
};
const baseUrl = (__ENV.WS_URL || 'ws://localhost:8080/ws');
const sessionHoldDurationsMs = (__ENV.SESSION_HOLD_MS || '2000')
  .split(',')
  .map((duration) => Number(duration.trim()));

if (sessionHoldDurationsMs.some((duration) => !Number.isFinite(duration) || duration < 1)) {
  throw new Error('SESSION_HOLD_MS must be a positive number or a comma-separated list of positive numbers.');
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
    websocket_sessions: {
      executor: 'ramping-vus',
      startVUs: 1,
      stages: profiles[profileName],
      gracefulRampDown: '5s',
    },
  },
  thresholds: {
    checks: ['rate>0.99'],
    ws_connecting: ['p(95)<1000'],
    websocket_echo_success: ['count>0'],
  },
};

export default function () {
  const sessionHoldMs = sessionHoldDurationsMs[(__VU + __ITER) % sessionHoldDurationsMs.length];
  const response = ws.connect(baseUrl, {}, (socket) => {
    socket.on('open', () => {
      socket.send(JSON.stringify({ type: 'echo', data: 'k6-validation' }));
    });

    socket.on('message', (rawMessage) => {
      let message;
      try {
        message = JSON.parse(rawMessage);
      } catch {
        message = null;
      }

      const echoed = check(message, {
        'server echoes the test payload': (value) => value?.type === 'echo' && value.data === 'k6-validation',
        'server identifies the instance': (value) => typeof value?.instanceId === 'string',
      });
      if (echoed) {
        successfulEchoes.add(1, { instance_id: message.instanceId });
        instanceCounters[message.instanceId]?.add(1);
      }
      socket.setTimeout(() => socket.close(), sessionHoldMs);
    });

    socket.setTimeout(() => socket.close(), sessionHoldMs + 5000);
  });

  check(response, { 'WebSocket upgrade succeeds': (res) => res && res.status === 101 });
}
