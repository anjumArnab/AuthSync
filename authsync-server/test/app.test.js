const { test, before, after } = require('node:test');
const assert = require('node:assert');
const { createApp } = require('../src/app');

let server;
let base;

before(async () => {
  server = createApp().listen(0);
  await new Promise((resolve) => server.once('listening', resolve));
  base = `http://127.0.0.1:${server.address().port}`;
});

after(() => server.close());

test('GET /health reports OK without auth', async () => {
  const res = await fetch(`${base}/health`);
  assert.strictEqual(res.status, 200);
  assert.strictEqual((await res.json()).status, 'OK');
});

test('POST /api/generateCustomToken requires a bearer token', async () => {
  const res = await fetch(`${base}/api/generateCustomToken`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ uid: 'abc' }),
  });
  assert.strictEqual(res.status, 401);
  assert.strictEqual((await res.json()).error, 'Unauthorized');
});

test('GET /api/userProfile/:uid requires a bearer token', async () => {
  const res = await fetch(`${base}/api/userProfile/abc`);
  assert.strictEqual(res.status, 401);
});

test('removed /api/validateToken is not exposed', async () => {
  const res = await fetch(`${base}/api/validateToken`, { method: 'POST' });
  assert.notStrictEqual(res.status, 200);
});

test('unknown routes return 404 JSON', async () => {
  const res = await fetch(`${base}/nope`);
  assert.strictEqual(res.status, 404);
  assert.strictEqual((await res.json()).error, 'Not Found');
});
