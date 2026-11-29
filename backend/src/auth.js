const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const crypto = require('node:crypto');

// Ensures there is at least one admin account. On the very first start the
// account is created from ADMIN_USERNAME / ADMIN_PASSWORD (or a random password
// that is printed once to the log).
function ensureAdmin(db, config, log = console) {
  const count = db.prepare('SELECT COUNT(*) n FROM admins').get().n;
  if (count > 0) return null;
  const password = config.adminPassword || crypto.randomBytes(9).toString('base64url');
  db.prepare('INSERT INTO admins (username, password_hash, created_at) VALUES (?, ?, ?)')
    .run(config.adminUsername, bcrypt.hashSync(password, 10), new Date().toISOString());
  if (!config.adminPassword) {
    log.warn(`[alasr] Admin account created: username="${config.adminUsername}" password="${password}" — change it in the admin panel.`);
  }
  return password;
}

function login(db, config, username, password) {
  const row = db.prepare('SELECT id, username, password_hash FROM admins WHERE username = ?').get(String(username || ''));
  if (!row || !bcrypt.compareSync(String(password || ''), row.password_hash)) return null;
  return jwt.sign({ sub: row.id, username: row.username }, config.jwtSecret, { expiresIn: config.jwtTtl });
}

function requireAdmin(config) {
  return (req, res, next) => {
    const h = req.get('authorization') || '';
    const token = h.startsWith('Bearer ') ? h.slice(7) : null;
    if (!token) return res.status(401).json({ error: 'unauthorized' });
    try {
      req.admin = jwt.verify(token, config.jwtSecret);
      return next();
    } catch {
      return res.status(401).json({ error: 'unauthorized' });
    }
  };
}

function changePassword(db, adminId, current, next) {
  const row = db.prepare('SELECT password_hash FROM admins WHERE id = ?').get(adminId);
  if (!row || !bcrypt.compareSync(String(current || ''), row.password_hash)) return false;
  db.prepare('UPDATE admins SET password_hash = ? WHERE id = ?').run(bcrypt.hashSync(String(next), 10), adminId);
  return true;
}

module.exports = { ensureAdmin, login, requireAdmin, changePassword };
