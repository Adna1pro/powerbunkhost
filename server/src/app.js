const express = require('express');
const helmet = require('helmet');
const { rateLimit } = require('express-rate-limit');
const { HttpError } = require('./http');

/**
 * The API. verifyToken(idToken) returns the Firebase token's claims or throws;
 * it is passed in so tests can run without Firebase.
 */
function createApp({ pool, verifyToken, ratePerMinute = 600 }) {
  const app = express();
  app.set('trust proxy', Number(process.env.TRUST_PROXY || 0));
  app.use(helmet());
  app.use(express.json({ limit: '256kb' }));

  // For the load balancer: is the server up and can it reach MySQL?
  app.get('/health', async (req, res) => {
    await pool.query('SELECT 1');
    res.json({ ok: true });
  });

  const v1 = express.Router();
  app.use('/v1', v1);
  v1.use(require('./routes/public')(pool));

  // Everything below needs a Firebase sign-in (guests have one too).
  v1.use(async (req, res, next) => {
    const token = /^Bearer (.+)$/.exec(req.get('authorization') || '')?.[1];
    if (!token) throw new HttpError(401, 'signed_out', 'Sign in first');
    try {
      req.auth = await verifyToken(token);
    } catch {
      throw new HttpError(401, 'signed_out', 'Sign in again');
    }
    req.uid = req.auth.uid;
    next();
  });
  v1.use(rateLimit({
    windowMs: 60_000,
    limit: ratePerMinute,
    keyGenerator: (req) => req.uid, // per account: many phones share one IP
    standardHeaders: true,
    legacyHeaders: false,
  }));

  // Remember that MySQL now holds data Firestore doesn't have, so a second
  // import can't wipe it (see scripts/import.js). Set before the write: a
  // flag without a write is harmless, a write without the flag is not.
  v1.use(async (req, res, next) => {
    if (req.method !== 'GET') {
      await pool.query('UPDATE import_state SET has_app_writes = TRUE WHERE NOT has_app_writes');
    }
    next();
  });

  v1.use('/me', require('./routes/me')(pool));
  v1.use('/me/chargers', require('./routes/chargers')(pool));
  v1.use(require('./routes/map')(pool));
  v1.use('/requests', require('./routes/requests')(pool));
  v1.use('/admin', require('./routes/admin')(pool));

  app.use((req, res) => res.status(404).json({ error: 'not_found', message: 'Not found' }));
  app.use((err, req, res, next) => { // eslint-disable-line no-unused-vars
    const status = err.status || 500;
    if (status >= 500) console.error(`${req.method} ${req.path}`, err);
    res.status(status).json({
      error: err.code && status < 500 ? err.code : 'server_error',
      message: status < 500 ? err.message : 'Something went wrong',
    });
  });
  return app;
}

module.exports = { createApp };
