const fs = require('fs');
const mysql = require('mysql2/promise');

/** Connection settings from .env / the environment. */
function dbConfig(extra = {}) {
  const e = process.env;
  const host = e.DB_HOST || '127.0.0.1';
  return {
    host,
    // MySQL 8's default login needs this without TLS. Only safe on this
    // computer: over a network, use DB_SSL_CA instead.
    allowPublicKeyRetrieval: ['127.0.0.1', 'localhost'].includes(host),
    port: Number(e.DB_PORT || 3306),
    user: e.DB_USER,
    password: e.DB_PASSWORD,
    database: e.DB_NAME || 'powerbunk_app',
    charset: 'utf8mb4',
    // Times are UTC text, so no microseconds are lost in a JS Date.
    dateStrings: true,
    timezone: 'Z',
    ...(e.DB_SSL_CA ? { ssl: { ca: fs.readFileSync(e.DB_SSL_CA) } } : {}),
    ...extra,
  };
}

function createPool(extra) {
  return mysql.createPool(dbConfig({ connectionLimit: 10, ...extra }));
}

/** Runs fn(conn) in a transaction: everything is saved, or nothing. */
async function inTransaction(pool, fn) {
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const out = await fn(conn);
    await conn.commit();
    return out;
  } catch (e) {
    await conn.rollback().catch(() => {});
    throw e;
  } finally {
    conn.release();
  }
}

module.exports = { dbConfig, createPool, inTransaction };
