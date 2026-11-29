const path = require('node:path');
const crypto = require('node:crypto');

const env = process.env;

const config = {
  port: Number(env.PORT || 8080),
  dbPath: env.DB_PATH || path.join(__dirname, '..', 'data', 'alasr.db'),
  adminUsername: env.ADMIN_USERNAME || 'admin',
  // Set ADMIN_PASSWORD in production. In development a random one is generated and printed.
  adminPassword: env.ADMIN_PASSWORD || '',
  jwtSecret: env.JWT_SECRET || crypto.randomBytes(32).toString('hex'),
  jwtTtl: env.JWT_TTL || '12h',
  corsOrigins: (env.CORS_ORIGINS || '*').split(',').map((s) => s.trim()).filter(Boolean),
  adminStaticDir: env.ADMIN_STATIC_DIR || path.join(__dirname, '..', '..', 'admin', 'dist'),
  trustProxy: env.TRUST_PROXY === '1' || env.TRUST_PROXY === 'true',
};

module.exports = config;
