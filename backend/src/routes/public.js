const express = require('express');
const rateLimit = require('express-rate-limit');
const { str, int, isDeviceId, platform, EVENT_TYPES, isoTime } = require('../validate');
const { getAppConfig } = require('../db');

const MAX_EVENTS_PER_BATCH = 100;

function publicRouter(db) {
  const r = express.Router();

  r.use(rateLimit({ windowMs: 60_000, limit: 120, standardHeaders: 'draft-7', legacyHeaders: false }));

  const upsertDevice = db.prepare(`
    INSERT INTO devices (id, platform, os_version, app_version, language, country, timezone, device_model, first_seen, last_seen, sessions)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0)
    ON CONFLICT(id) DO UPDATE SET
      platform = excluded.platform,
      os_version = COALESCE(excluded.os_version, devices.os_version),
      app_version = COALESCE(excluded.app_version, devices.app_version),
      language = COALESCE(excluded.language, devices.language),
      country = COALESCE(excluded.country, devices.country),
      timezone = COALESCE(excluded.timezone, devices.timezone),
      device_model = COALESCE(excluded.device_model, devices.device_model),
      last_seen = excluded.last_seen
  `);

  // Register or refresh an anonymous device. Called on every app start.
  r.post('/devices/register', (req, res) => {
    const b = req.body || {};
    if (!isDeviceId(b.deviceId)) return res.status(400).json({ error: 'deviceId must be a UUID' });
    const now = new Date().toISOString();
    const country = str(b.country, 2);
    upsertDevice.run(
      b.deviceId.toLowerCase(),
      platform(b.platform),
      str(b.osVersion, 32),
      str(b.appVersion, 16),
      str(b.language, 8),
      country ? country.toUpperCase() : null,
      str(b.timezone, 64),
      str(b.deviceModel, 64),
      now,
      now,
    );
    res.json({ ok: true });
  });

  const deviceExists = db.prepare('SELECT 1 FROM devices WHERE id = ?');
  const insertEvent = db.prepare('INSERT INTO events (device_id, type, surah, ayah, value, created_at) VALUES (?, ?, ?, ?, ?, ?)');
  const touchDevice = db.prepare('UPDATE devices SET last_seen = ?, sessions = sessions + ? WHERE id = ?');

  // Batch of usage events: { deviceId, events: [{ type, surah?, ayah?, value?, ts? }] }
  r.post('/events', (req, res) => {
    const b = req.body || {};
    if (!isDeviceId(b.deviceId)) return res.status(400).json({ error: 'deviceId must be a UUID' });
    if (!Array.isArray(b.events)) return res.status(400).json({ error: 'events must be an array' });
    const id = b.deviceId.toLowerCase();
    if (!deviceExists.get(id)) return res.status(404).json({ error: 'device not registered' });

    let accepted = 0;
    let sessions = 0;
    db.exec('BEGIN');
    try {
      for (const e of b.events.slice(0, MAX_EVENTS_PER_BATCH)) {
        if (!e || !EVENT_TYPES.has(e.type)) continue;
        insertEvent.run(id, e.type, int(e.surah, 1, 114), int(e.ayah, 1, 286), str(e.value, 64), isoTime(e.ts));
        if (e.type === 'app_open') sessions += 1;
        accepted += 1;
      }
      touchDevice.run(new Date().toISOString(), sessions, id);
      db.exec('COMMIT');
    } catch (err) {
      db.exec('ROLLBACK');
      throw err;
    }
    res.json({ ok: true, accepted });
  });

  // Remote config managed from the admin panel.
  r.get('/config', (_req, res) => {
    res.set('Cache-Control', 'public, max-age=300');
    res.json(getAppConfig(db));
  });

  const activeAnnouncements = db.prepare(`
    SELECT id, title_az, title_ru, body_az, body_ru, created_at
    FROM announcements
    WHERE active = 1
      AND (starts_at IS NULL OR starts_at <= ?)
      AND (ends_at IS NULL OR ends_at >= ?)
    ORDER BY created_at DESC
    LIMIT 20
  `);

  r.get('/announcements', (req, res) => {
    const lang = req.query.lang === 'ru' ? 'ru' : 'az';
    const now = new Date().toISOString();
    const items = activeAnnouncements.all(now, now).map((a) => ({
      id: a.id,
      title: a[`title_${lang}`] || a.title_az || a.title_ru,
      body: a[`body_${lang}`] || a.body_az || a.body_ru,
      createdAt: a.created_at,
    }));
    res.json({ items });
  });

  return r;
}

module.exports = publicRouter;
