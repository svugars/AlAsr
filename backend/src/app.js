const fs = require('node:fs');
const path = require('node:path');
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const publicRouter = require('./routes/public');
const adminRouter = require('./routes/admin');

function createApp(db, config) {
  const app = express();
  if (config.trustProxy) app.set('trust proxy', 1);
  app.disable('x-powered-by');
  app.use(helmet({ contentSecurityPolicy: false }));
  app.use(cors({ origin: config.corsOrigins.includes('*') ? true : config.corsOrigins }));
  app.use(express.json({ limit: '256kb' }));

  app.get('/health', (_req, res) => res.json({ ok: true }));
  app.get('/privacy', require('./privacy'));
  app.use('/api/v1', publicRouter(db));
  app.use('/api/admin', adminRouter(db, config));

  // Serve the built admin panel (admin/dist) at /admin
  if (fs.existsSync(path.join(config.adminStaticDir, 'index.html'))) {
    app.use('/admin', express.static(config.adminStaticDir, { index: 'index.html' }));
    app.get(/^\/admin(\/.*)?$/, (_req, res) => res.sendFile(path.join(config.adminStaticDir, 'index.html')));
    app.get('/', (_req, res) => res.redirect('/admin/'));
  }

  app.use((_req, res) => res.status(404).json({ error: 'not found' }));
  // eslint-disable-next-line no-unused-vars
  app.use((err, _req, res, _next) => {
    if (err.type === 'entity.parse.failed') return res.status(400).json({ error: 'invalid JSON' });
    console.error(err);
    res.status(500).json({ error: 'internal error' });
  });
  return app;
}

module.exports = createApp;
