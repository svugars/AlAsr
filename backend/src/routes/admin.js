const express = require('express');
const rateLimit = require('express-rate-limit');
const { login, requireAdmin, changePassword } = require('../auth');
const stats = require('../stats');
const { getAppConfig, setAppConfig } = require('../db');
const { str, int } = require('../validate');

function adminRouter(db, config) {
  const r = express.Router();

  r.post('/login', rateLimit({ windowMs: 15 * 60_000, limit: 20, standardHeaders: 'draft-7', legacyHeaders: false }), (req, res) => {
    const token = login(db, config, req.body?.username, req.body?.password);
    if (!token) return res.status(401).json({ error: 'invalid credentials' });
    res.json({ token });
  });

  r.use(requireAdmin(config));

  r.get('/me', (req, res) => res.json({ username: req.admin.username }));

  r.post('/password', (req, res) => {
    const next = String(req.body?.newPassword || '');
    if (next.length < 8) return res.status(400).json({ error: 'password must be at least 8 characters' });
    if (!changePassword(db, req.admin.sub, req.body?.currentPassword, next)) {
      return res.status(400).json({ error: 'current password is wrong' });
    }
    res.json({ ok: true });
  });

  // ---- Statistics ----
  const days = (q) => int(q, 1, 365) || 30;

  r.get('/stats/overview', (_req, res) => res.json(stats.overview(db)));
  r.get('/stats/timeseries', (req, res) => res.json(stats.timeseries(db, days(req.query.days))));
  r.get('/stats/breakdowns', (_req, res) => res.json(stats.breakdowns(db)));
  r.get('/stats/content', (req, res) => res.json(stats.content(db, days(req.query.days))));
  r.get('/stats/retention', (_req, res) => res.json(stats.retention(db)));

  // ---- Devices (anonymous users) ----
  const SORTS = { last_seen: 'last_seen', first_seen: 'first_seen', sessions: 'sessions' };
  r.get('/devices', (req, res) => {
    const limit = int(req.query.limit, 1, 200) || 50;
    const offset = int(req.query.offset, 0, 1e9) || 0;
    const sort = SORTS[req.query.sort] || 'last_seen';
    const where = [];
    const params = [];
    if (req.query.platform) { where.push('platform = ?'); params.push(String(req.query.platform)); }
    if (req.query.q) {
      where.push('(id LIKE ? OR country LIKE ? OR device_model LIKE ? OR app_version LIKE ?)');
      const like = `%${String(req.query.q).slice(0, 64)}%`;
      params.push(like, like, like, like);
    }
    const w = where.length ? `WHERE ${where.join(' AND ')}` : '';
    const total = db.prepare(`SELECT COUNT(*) n FROM devices ${w}`).get(...params).n;
    const items = db.prepare(`SELECT * FROM devices ${w} ORDER BY ${sort} DESC LIMIT ? OFFSET ?`).all(...params, limit, offset);
    res.json({ total, items });
  });

  r.get('/devices/:id', (req, res) => {
    const device = db.prepare('SELECT * FROM devices WHERE id = ?').get(req.params.id);
    if (!device) return res.status(404).json({ error: 'not found' });
    const events = db.prepare('SELECT type, surah, ayah, value, created_at FROM events WHERE device_id = ? ORDER BY created_at DESC LIMIT 100').all(req.params.id);
    res.json({ device, events });
  });

  r.delete('/devices/:id', (req, res) => {
    const info = db.prepare('DELETE FROM devices WHERE id = ?').run(req.params.id);
    res.json({ ok: info.changes > 0 });
  });

  // CSV export of devices
  r.get('/export/devices.csv', (_req, res) => {
    const rows = db.prepare('SELECT * FROM devices ORDER BY first_seen').all();
    const cols = ['id', 'platform', 'os_version', 'app_version', 'language', 'country', 'timezone', 'device_model', 'first_seen', 'last_seen', 'sessions'];
    const esc = (v) => (v === null || v === undefined ? '' : `"${String(v).replace(/"/g, '""')}"`);
    res.set('Content-Type', 'text/csv; charset=utf-8');
    res.set('Content-Disposition', 'attachment; filename="alasr-devices.csv"');
    res.send([cols.join(','), ...rows.map((r0) => cols.map((c) => esc(r0[c])).join(','))].join('\n'));
  });

  // ---- Announcements ----
  const annFields = (b) => ({
    title_az: str(b.title_az, 200) || '',
    title_ru: str(b.title_ru, 200) || '',
    body_az: str(b.body_az, 4000) || '',
    body_ru: str(b.body_ru, 4000) || '',
    active: b.active === false || b.active === 0 ? 0 : 1,
    starts_at: b.starts_at ? new Date(b.starts_at).toISOString() : null,
    ends_at: b.ends_at ? new Date(b.ends_at).toISOString() : null,
  });
  const validDates = (b) => [b.starts_at, b.ends_at].every((d) => !d || !Number.isNaN(new Date(d).getTime()));

  r.get('/announcements', (_req, res) => {
    res.json({ items: db.prepare('SELECT * FROM announcements ORDER BY created_at DESC').all() });
  });

  r.post('/announcements', (req, res) => {
    const b = req.body || {};
    if (!validDates(b)) return res.status(400).json({ error: 'invalid date' });
    const f = annFields(b);
    if (!f.title_az && !f.title_ru) return res.status(400).json({ error: 'title is required' });
    const now = new Date().toISOString();
    const info = db.prepare(`INSERT INTO announcements (title_az, title_ru, body_az, body_ru, active, starts_at, ends_at, created_at, updated_at)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`).run(f.title_az, f.title_ru, f.body_az, f.body_ru, f.active, f.starts_at, f.ends_at, now, now);
    res.status(201).json(db.prepare('SELECT * FROM announcements WHERE id = ?').get(info.lastInsertRowid));
  });

  r.put('/announcements/:id', (req, res) => {
    const b = req.body || {};
    if (!validDates(b)) return res.status(400).json({ error: 'invalid date' });
    const f = annFields(b);
    const info = db.prepare(`UPDATE announcements SET title_az = ?, title_ru = ?, body_az = ?, body_ru = ?, active = ?, starts_at = ?, ends_at = ?, updated_at = ?
      WHERE id = ?`).run(f.title_az, f.title_ru, f.body_az, f.body_ru, f.active, f.starts_at, f.ends_at, new Date().toISOString(), req.params.id);
    if (!info.changes) return res.status(404).json({ error: 'not found' });
    res.json(db.prepare('SELECT * FROM announcements WHERE id = ?').get(req.params.id));
  });

  r.delete('/announcements/:id', (req, res) => {
    const info = db.prepare('DELETE FROM announcements WHERE id = ?').run(req.params.id);
    res.json({ ok: info.changes > 0 });
  });

  // ---- Remote app config ----
  r.get('/config', (_req, res) => res.json(getAppConfig(db)));

  r.put('/config', (req, res) => {
    const b = req.body;
    if (!b || typeof b !== 'object' || Array.isArray(b)) return res.status(400).json({ error: 'config must be an object' });
    if (b.reciters && (!Array.isArray(b.reciters) || !b.reciters.every((x) => x && x.id && x.name))) {
      return res.status(400).json({ error: 'reciters must be [{id, name}]' });
    }
    const merged = { ...getAppConfig(db), ...b };
    if (JSON.stringify(merged).length > 20_000) return res.status(400).json({ error: 'config too large' });
    setAppConfig(db, merged);
    res.json(merged);
  });

  return r;
}

module.exports = adminRouter;
