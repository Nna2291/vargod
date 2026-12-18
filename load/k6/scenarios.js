import http from 'k6/http';
import { check, sleep } from 'k6';

const BASE = __ENV.BASE_URL || 'http://api:8080';
const EMAIL = __ENV.TEST_EMAIL || 'load-test@example.test';
const PASSWORD = __ENV.TEST_PASSWORD || 'load-test-password';
const mode = __ENV.MODE || 'smoke';
const rate = Number(__ENV.RATE || 50);
const duration = __ENV.DURATION || '2m';
const maxVUs = Number(__ENV.MAX_VUS || 520);
http.setResponseCallback(http.expectedStatuses({ min: 200, max: 499 }));

const arrivalScenario = (targetRate, runDuration) => ({
  scenarios: {
    fixed_arrival_rate: {
      executor: 'constant-arrival-rate',
      rate: targetRate,
      timeUnit: '1s',
      duration: runDuration,
      preAllocatedVUs: Number(__ENV.PREALLOCATED_VUS) || Math.max(50, Math.min(targetRate * 2, maxVUs)),
      maxVUs,
      gracefulStop: '0s',
    },
  },
  thresholds: {
    http_req_duration: ['p(95)<500'],
    http_req_failed: ['rate<0.01'],
    dropped_iterations: ['count==0'],
  },
});

const capacityStages = ( __ENV.CAPACITY_RATES || '25,50,75,100,125,150,175,200' )
  .split(',')
  .map((target) => ({ target: Number(target), duration: __ENV.CAPACITY_STEP || '30s' }));
if (__ENV.RECOVERY_DURATION) {
  const recoveryRate = Number(__ENV.RECOVERY_RATE || 200);
  capacityStages.push({ target: recoveryRate, duration: __ENV.RECOVERY_RAMP_DURATION || '5s' });
  capacityStages.push({ target: recoveryRate, duration: __ENV.RECOVERY_DURATION });
}

export const options = mode === 'smoke'
  ? { vus: 1, iterations: 5 }
  : mode === 'fixed' || mode === 'geo'
    ? arrivalScenario(rate, duration)
    : mode === 'capacity'
      ? {
          scenarios: {
            capacity: {
              executor: 'ramping-arrival-rate',
              startRate: Number(__ENV.START_RATE || 25),
              timeUnit: '1s',
              preAllocatedVUs: Number(__ENV.PREALLOCATED_VUS) || 100,
              maxVUs,
              stages: capacityStages,
              gracefulStop: '0s',
            },
          },
        }
      : mode === 'stress'
        ? {
            stages: [
              { duration: '30s', target: 20 },
              { duration: '30s', target: 120 },
              { duration: '30s', target: 220 },
              { duration: '30s', target: 320 },
              { duration: '30s', target: 420 },
              { duration: '30s', target: 520 },
              { duration: '30s', target: 20 },
              { duration: '90s', target: 20 },
            ],
          }
        : mode === 'soak' || mode === 'errors'
          ? { vus: Number(__ENV.VUS || 20), duration }
          : { stages: [{ duration: '1m', target: 20 }, { duration: '1m', target: 40 }, { duration: '1m', target: 60 }, { duration: '1m', target: 80 }, { duration: '1m', target: 100 }] };

export function setup() {
  const headers = { 'Content-Type': 'application/json' };
  const email = EMAIL.replace('@', `-${Date.now()}@`);
  let response = http.post(`${BASE}/api/auth/register`, JSON.stringify({ email, password: PASSWORD }), { headers });
  if (response.status === 409) response = http.post(`${BASE}/api/auth/login`, JSON.stringify({ email, password: PASSWORD }), { headers });
  check(response, { 'test user authenticated or registered': (r) => r.status === 200 || r.status === 201 });
  return { token: response.status === 200 || response.status === 201 ? response.json('token') : '' };
}

export default function (data) {
  const headers = { Authorization: `Bearer ${data.token}` };
  if (mode === 'geo') {
    const response = http.get(`${BASE}/api/integrations/geolocation/8.8.8.8`, { headers });
    check(response, {
      'geolocation mock responded': (r) => r.status === 200,
      'geolocation returned the requested address': (r) => r.status === 200 && r.json('ip') === '8.8.8.8',
    });
    return;
  }
  if (mode === 'fixed' || mode === 'capacity') {
    const response = http.get(`${BASE}/api/auth/me`, { headers });
    check(response, { 'authenticated user returned': (r) => r.status === 200 });
    return;
  }

  http.get(`${BASE}/api/models`, { headers });
  sleep(0.2 + Math.random() * 0.8);
  if (mode === 'errors' && Math.random() < Number(__ENV.ERROR_RATE || 0.1)) {
    const bad = http.post(`${BASE}/api/experiments`, '{"modelCode":"NOT_A_MODEL"}', { headers: { ...headers, 'Content-Type': 'application/json' } });
    check(bad, { 'invalid operation rejected': (r) => r.status >= 400 && r.status < 500 });
  } else {
    const response = http.get(`${BASE}/api/auth/me`, { headers });
    check(response, { 'authenticated user returned': (r) => r.status === 200 });
  }
  sleep(1 + Math.random() * 2);
}
