// Aggregate statistics for the admin dashboard. All dates are UTC (ISO-8601 strings).

const DAY = 864e5;

function isoDaysAgo(days) {
  return new Date(Date.now() - days * DAY).toISOString();
}

function startOfTodayIso() {
  const d = new Date();
  d.setUTCHours(0, 0, 0, 0);
  return d.toISOString();
}

function lastNDays(n) {
  const out = [];
  const d = new Date();
  d.setUTCHours(0, 0, 0, 0);
  for (let i = n - 1; i >= 0; i -= 1) out.push(new Date(d.getTime() - i * DAY).toISOString().slice(0, 10));
  return out;
}

function overview(db) {
  const today = startOfTodayIso();
  const one = (sql, ...p) => db.prepare(sql).get(...p).n;
  return {
    totalDevices: one('SELECT COUNT(*) n FROM devices'),
    newToday: one('SELECT COUNT(*) n FROM devices WHERE first_seen >= ?', today),
    new7d: one('SELECT COUNT(*) n FROM devices WHERE first_seen >= ?', isoDaysAgo(7)),
    dau: one('SELECT COUNT(*) n FROM devices WHERE last_seen >= ?', isoDaysAgo(1)),
    wau: one('SELECT COUNT(*) n FROM devices WHERE last_seen >= ?', isoDaysAgo(7)),
    mau: one('SELECT COUNT(*) n FROM devices WHERE last_seen >= ?', isoDaysAgo(30)),
    sessionsToday: one("SELECT COUNT(*) n FROM events WHERE type = 'app_open' AND created_at >= ?", today),
    ayahPlaysToday: one("SELECT COUNT(*) n FROM events WHERE type = 'ayah_play' AND created_at >= ?", today),
    totalSessions: one('SELECT COALESCE(SUM(sessions), 0) n FROM devices'),
  };
}

function timeseries(db, days) {
  const labels = lastNDays(days);
  const since = `${labels[0]}T00:00:00.000Z`;
  const toMap = (rows) => Object.fromEntries(rows.map((r) => [r.day, r.n]));

  const installs = toMap(db.prepare(
    'SELECT substr(first_seen, 1, 10) day, COUNT(*) n FROM devices WHERE first_seen >= ? GROUP BY day',
  ).all(since));
  const active = toMap(db.prepare(
    'SELECT substr(created_at, 1, 10) day, COUNT(DISTINCT device_id) n FROM events WHERE created_at >= ? GROUP BY day',
  ).all(since));
  const sessions = toMap(db.prepare(
    "SELECT substr(created_at, 1, 10) day, COUNT(*) n FROM events WHERE type = 'app_open' AND created_at >= ? GROUP BY day",
  ).all(since));
  const plays = toMap(db.prepare(
    "SELECT substr(created_at, 1, 10) day, COUNT(*) n FROM events WHERE type = 'ayah_play' AND created_at >= ? GROUP BY day",
  ).all(since));

  return labels.map((day) => ({
    day,
    installs: installs[day] || 0,
    active: active[day] || 0,
    sessions: sessions[day] || 0,
    ayahPlays: plays[day] || 0,
  }));
}

function breakdowns(db) {
  const group = (col) => db.prepare(
    `SELECT COALESCE(${col}, 'unknown') key, COUNT(*) n FROM devices GROUP BY key ORDER BY n DESC LIMIT 20`,
  ).all();
  return {
    platform: group('platform'),
    language: group('language'),
    country: group('country'),
    appVersion: group('app_version'),
  };
}

function content(db, days) {
  const since = isoDaysAgo(days);
  return {
    topSurahs: db.prepare(
      "SELECT surah, COUNT(*) n FROM events WHERE type = 'surah_open' AND surah IS NOT NULL AND created_at >= ? GROUP BY surah ORDER BY n DESC LIMIT 15",
    ).all(since),
    topAyahs: db.prepare(
      "SELECT surah, ayah, COUNT(*) n FROM events WHERE type = 'ayah_play' AND surah IS NOT NULL AND created_at >= ? GROUP BY surah, ayah ORDER BY n DESC LIMIT 15",
    ).all(since),
    reciters: db.prepare(
      "SELECT value key, COUNT(*) n FROM events WHERE type = 'ayah_play' AND value IS NOT NULL AND created_at >= ? GROUP BY value ORDER BY n DESC LIMIT 10",
    ).all(since),
    features: db.prepare(
      'SELECT type key, COUNT(*) n FROM events WHERE created_at >= ? GROUP BY type ORDER BY n DESC',
    ).all(since),
    screens: db.prepare(
      "SELECT value key, COUNT(*) n FROM events WHERE type = 'screen_view' AND value IS NOT NULL AND created_at >= ? GROUP BY value ORDER BY n DESC LIMIT 10",
    ).all(since),
  };
}

// Share of devices installed in a cohort window that came back on day N or later.
function retention(db) {
  const calc = (n) => {
    const row = db.prepare(`
      SELECT COUNT(*) total,
             SUM(CASE WHEN julianday(last_seen) - julianday(first_seen) >= ? THEN 1 ELSE 0 END) kept
      FROM devices
      WHERE first_seen <= ? AND first_seen >= ?
    `).get(n, isoDaysAgo(n), isoDaysAgo(n + 30));
    return { day: n, cohort: row.total, retained: row.kept || 0, rate: row.total ? (row.kept || 0) / row.total : 0 };
  };
  return [calc(1), calc(7), calc(30)];
}

module.exports = { overview, timeseries, breakdowns, content, retention };
