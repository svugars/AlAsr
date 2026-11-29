// Small input-sanitising helpers (no external schema library needed).

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

function str(v, max = 64) {
  if (v === undefined || v === null) return null;
  const s = String(v).trim();
  return s ? s.slice(0, max) : null;
}

function int(v, min, max) {
  const n = Number(v);
  if (!Number.isInteger(n) || n < min || n > max) return null;
  return n;
}

function isDeviceId(v) {
  return typeof v === 'string' && UUID_RE.test(v);
}

const PLATFORMS = new Set(['android', 'ios', 'web', 'other']);
function platform(v) {
  const p = String(v || '').toLowerCase();
  return PLATFORMS.has(p) ? p : 'other';
}

// Event types the app may send. Anything else is rejected.
const EVENT_TYPES = new Set([
  'app_open',
  'screen_view',
  'surah_open',
  'ayah_play',
  'ayah_bookmark',
  'qibla_open',
  'prayer_times_view',
  'notification_toggle',
  'language_change',
  'reciter_change',
]);

function isoTime(v) {
  if (!v) return new Date().toISOString();
  const d = new Date(v);
  if (Number.isNaN(d.getTime())) return new Date().toISOString();
  // Clamp to "not in the future" and "not older than 30 days" so queued offline events are accepted.
  const now = Date.now();
  const t = Math.min(Math.max(d.getTime(), now - 30 * 864e5), now);
  return new Date(t).toISOString();
}

module.exports = { str, int, isDeviceId, platform, EVENT_TYPES, isoTime };
