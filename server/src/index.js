require('dotenv').config({ quiet: true });
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { createApp } = require('./app');
const { createPool } = require('./db');

// Checking a sign-in token needs only the project id, no secret key.
initializeApp({ projectId: process.env.FIREBASE_PROJECT_ID || 'powerbunk-7ba9e' });

const pool = createPool();
const app = createApp({ pool, verifyToken: (t) => getAuth().verifyIdToken(t) });
const port = Number(process.env.PORT || 3000);
const server = app.listen(port, () => console.log(`Powerbunk API on port ${port}`));

// Finish the open requests before stopping (deploys, Ctrl-C).
for (const sig of ['SIGTERM', 'SIGINT']) {
  process.on(sig, () => server.close(() => pool.end().then(() => process.exit(0))));
}
