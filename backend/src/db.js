const fs = require('node:fs');
const path = require('node:path');
const { DatabaseSync } = require('node:sqlite');

const DEFAULT_APP_CONFIG = {
  // Quran editions on api.alquran.cloud used by the mobile app
  quranEditions: {
    arabic: 'quran-uthmani',
    az: 'az.mammadaliyev',
    ru: 'ru.kuliev',
  },
  // Reciters available for per-ayah audio (folders on everyayah.com)
  reciters: [
    { id: 'Alafasy_128kbps', name: 'Mishary Rashid Alafasy' },
    { id: 'Abdul_Basit_Murattal_192kbps', name: 'Abdul Basit (Murattal)' },
    { id: 'Husary_128kbps', name: 'Mahmoud Khalil Al-Husary' },
    { id: 'Minshawy_Murattal_128kbps', name: 'Mohamed Siddiq Al-Minshawi' },
    { id: 'Abdurrahmaan_As-Sudais_192kbps', name: 'Abdurrahman As-Sudais' },
  ],
  defaultReciter: 'Alafasy_128kbps',
  // adhan calculation method used by default (user can change in the app)
  defaultCalculationMethod: 'turkey',
  defaultMadhab: 'hanafi',
  minSupportedVersion: '1.0.0',
};

function open(dbPath) {
  if (dbPath !== ':memory:') fs.mkdirSync(path.dirname(dbPath), { recursive: true });
  const db = new DatabaseSync(dbPath);
  db.exec('PRAGMA journal_mode = WAL; PRAGMA foreign_keys = ON; PRAGMA busy_timeout = 5000;');
  migrate(db);
  return db;
}

function migrate(db) {
  db.exec(`
    CREATE TABLE IF NOT EXISTS devices (
      id            TEXT PRIMARY KEY,
      platform      TEXT NOT NULL,
      os_version    TEXT,
      app_version   TEXT,
      language      TEXT,
      country       TEXT,
      timezone      TEXT,
      device_model  TEXT,
      first_seen    TEXT NOT NULL,
      last_seen     TEXT NOT NULL,
      sessions      INTEGER NOT NULL DEFAULT 0
    );
    CREATE INDEX IF NOT EXISTS idx_devices_last_seen ON devices(last_seen);
    CREATE INDEX IF NOT EXISTS idx_devices_first_seen ON devices(first_seen);

    CREATE TABLE IF NOT EXISTS events (
      id         INTEGER PRIMARY KEY AUTOINCREMENT,
      device_id  TEXT NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
      type       TEXT NOT NULL,
      surah      INTEGER,
      ayah       INTEGER,
      value      TEXT,
      created_at TEXT NOT NULL
    );
    CREATE INDEX IF NOT EXISTS idx_events_type_time ON events(type, created_at);
    CREATE INDEX IF NOT EXISTS idx_events_device ON events(device_id);
    CREATE INDEX IF NOT EXISTS idx_events_time ON events(created_at);

    CREATE TABLE IF NOT EXISTS announcements (
      id         INTEGER PRIMARY KEY AUTOINCREMENT,
      title_az   TEXT NOT NULL DEFAULT '',
      title_ru   TEXT NOT NULL DEFAULT '',
      body_az    TEXT NOT NULL DEFAULT '',
      body_ru    TEXT NOT NULL DEFAULT '',
      active     INTEGER NOT NULL DEFAULT 1,
      starts_at  TEXT,
      ends_at    TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    );

    CREATE TABLE IF NOT EXISTS settings (
      key   TEXT PRIMARY KEY,
      value TEXT NOT NULL
    );

    CREATE TABLE IF NOT EXISTS admins (
      id            INTEGER PRIMARY KEY AUTOINCREMENT,
      username      TEXT NOT NULL UNIQUE,
      password_hash TEXT NOT NULL,
      created_at    TEXT NOT NULL
    );
  `);

  const row = db.prepare("SELECT value FROM settings WHERE key = 'app_config'").get();
  if (!row) {
    db.prepare("INSERT INTO settings(key, value) VALUES ('app_config', ?)").run(JSON.stringify(DEFAULT_APP_CONFIG));
  }
}

function getAppConfig(db) {
  const row = db.prepare("SELECT value FROM settings WHERE key = 'app_config'").get();
  return { ...DEFAULT_APP_CONFIG, ...(row ? JSON.parse(row.value) : {}) };
}

function setAppConfig(db, cfg) {
  db.prepare("INSERT INTO settings(key, value) VALUES ('app_config', ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value")
    .run(JSON.stringify(cfg));
}

module.exports = { open, getAppConfig, setAppConfig, DEFAULT_APP_CONFIG };
