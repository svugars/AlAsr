const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const db = require('../src/db');
const { ensureAdmin } = require('../src/auth');
const createApp = require('../src/app');

const config = {
  adminUsername: 'admin',
  adminPassword: 'test-password-123',
  jwtSecret: 'test-secret',
  jwtTtl: '1h',
  corsOrigins: ['*'],
  adminStaticDir: '/nonexistent',
  trustProxy: false,
};

let server;
let base;

test.before(async () => {
  const database = db.open(':memory:');
  ensureAdmin(database, config);
  server = createApp(database, config).listen(0);
  await new Promise((r) => server.once('listening', r));
  base = `http://127.0.0.1:${server.address().port}`;
});

test.after(() => server.close());

const call = async (method, path, body, token) => {
  const res = await fetch(base + path, {
    method,
    headers: { 'content-type': 'application/json', ...(token ? { authorization: `Bearer ${token}` } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  let json = null;
  try { json = JSON.parse(text); } catch { /* csv */ }
  return { status: res.status, json, text };
};

test('device registration, events and statistics', async () => {
  const deviceId = crypto.randomUUID();

  let r = await call('POST', '/api/v1/devices/register', { deviceId: 'nope' });
  assert.equal(r.status, 400);

  r = await call('POST', '/api/v1/events', { deviceId, events: [{ type: 'app_open' }] });
  assert.equal(r.status, 404, 'events from unregistered device are rejected');

  r = await call('POST', '/api/v1/devices/register', { deviceId, platform: 'android', language: 'az', country: 'az', appVersion: '1.0.0' });
  assert.equal(r.status, 200);

  r = await call('POST', '/api/v1/events', {
    deviceId,
    events: [
      { type: 'app_open' },
      { type: 'surah_open', surah: 103 },
      { type: 'ayah_play', surah: 103, ayah: 1, value: 'Alafasy_128kbps' },
      { type: 'hack', value: 'x' },
    ],
  });
  assert.equal(r.status, 200);
  assert.equal(r.json.accepted, 3);

  r = await call('GET', '/api/admin/stats/overview');
  assert.equal(r.status, 401);

  r = await call('POST', '/api/admin/login', { username: 'admin', password: 'wrong' });
  assert.equal(r.status, 401);
  r = await call('POST', '/api/admin/login', { username: 'admin', password: config.adminPassword });
  assert.equal(r.status, 200);
  const { token } = r.json;

  r = await call('GET', '/api/admin/stats/overview', null, token);
  assert.equal(r.json.totalDevices, 1);
  assert.equal(r.json.sessionsToday, 1);
  assert.equal(r.json.ayahPlaysToday, 1);
  assert.equal(r.json.dau, 1);

  r = await call('GET', '/api/admin/stats/timeseries?days=7', null, token);
  assert.equal(r.json.length, 7);
  assert.equal(r.json[6].installs, 1);

  r = await call('GET', '/api/admin/stats/content', null, token);
  assert.deepEqual(r.json.topSurahs, [{ surah: 103, n: 1 }]);

  r = await call('GET', '/api/admin/stats/breakdowns', null, token);
  assert.deepEqual(r.json.country, [{ key: 'AZ', n: 1 }]);

  r = await call('GET', '/api/admin/stats/retention', null, token);
  assert.equal(r.json.length, 3);

  r = await call('GET', '/api/admin/devices?q=AZ', null, token);
  assert.equal(r.json.total, 1);
  assert.equal(r.json.items[0].sessions, 1);

  r = await call('GET', `/api/admin/devices/${deviceId}`, null, token);
  assert.equal(r.json.events.length, 3);

  r = await call('GET', '/api/admin/export/devices.csv', null, token);
  assert.match(r.text, new RegExp(deviceId));
});

test('announcements and remote config', async () => {
  const { json: { token } } = await call('POST', '/api/admin/login', { username: 'admin', password: config.adminPassword });

  let r = await call('POST', '/api/admin/announcements', { title_az: 'Salam', title_ru: 'Привет', body_az: 'Mətn', body_ru: 'Текст' }, token);
  assert.equal(r.status, 201);
  const id = r.json.id;

  r = await call('GET', '/api/v1/announcements?lang=ru');
  assert.equal(r.json.items[0].title, 'Привет');

  r = await call('PUT', `/api/admin/announcements/${id}`, { ...r.json.items[0], title_az: 'Salam', active: false }, token);
  assert.equal(r.json.active, 0);
  r = await call('GET', '/api/v1/announcements');
  assert.equal(r.json.items.length, 0);

  r = await call('GET', '/api/v1/config');
  assert.equal(r.json.quranEditions.az, 'az.mammadaliyev');

  r = await call('PUT', '/api/admin/config', { defaultReciter: 'Husary_128kbps' }, token);
  assert.equal(r.json.defaultReciter, 'Husary_128kbps');
  r = await call('GET', '/api/v1/config');
  assert.equal(r.json.defaultReciter, 'Husary_128kbps');
  assert.ok(r.json.reciters.length > 0, 'merge keeps other keys');

  r = await call('POST', '/api/admin/password', { currentPassword: 'bad', newPassword: '12345678' }, token);
  assert.equal(r.status, 400);
});

test('privacy policy page', async () => {
  const r = await fetch(`${base}/privacy`);
  assert.equal(r.status, 200);
  assert.match(await r.text(), /Privacy Policy/);
});
