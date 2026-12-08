import assert from 'node:assert/strict';
import test from 'node:test';

const baseUrl = process.env.TEST_BASE_URL || 'http://127.0.0.1:3000';

test('health is independent of PostgreSQL', async () => {
  const response = await fetch(`${baseUrl}/health`);
  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), { status: 'ok' });
});

test('acquisitions endpoint returns JSON', async () => {
  const response = await fetch(`${baseUrl}/api/acquisitions`);
  assert.equal(response.status, 200);
  assert.equal(response.headers.get('content-type')?.includes('application/json'), true);
  const body = await response.json();
  assert.equal(Array.isArray(body), true);
});

test('readiness endpoint reports the database state', async () => {
  const response = await fetch(`${baseUrl}/ready`);
  assert.ok([200, 503].includes(response.status));
  assert.equal(response.headers.get('content-type')?.includes('application/json'), true);
});
