const config = require('./config');
const db = require('./db');
const { ensureAdmin } = require('./auth');
const createApp = require('./app');

if (!process.env.JWT_SECRET) {
  console.warn('[alasr] JWT_SECRET is not set — a random one is used, admin sessions end on restart.');
}

const database = db.open(config.dbPath);
ensureAdmin(database, config);

const app = createApp(database, config);
app.listen(config.port, () => {
  console.log(`[alasr] API listening on http://0.0.0.0:${config.port}  (admin panel: /admin)`);
});
