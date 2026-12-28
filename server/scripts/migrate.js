// Creates the database if needed and runs each file in migrations/ once.
//   npm run migrate
const fs = require('fs');
const path = require('path');
const mysql = require('mysql2/promise');
require('dotenv').config({ quiet: true });
const { dbConfig } = require('../src/db');

async function migrate() {
  const cfg = dbConfig({ multipleStatements: true });
  const { database, ...server } = cfg;
  if (!/^\w+$/.test(database)) throw new Error('DB_NAME: letters, digits and _ only');

  // On AWS the database usually exists already and this user may not create
  // one, so only try when it is missing.
  const conn = await mysql.createConnection(server);
  try {
    const [found] = await conn.query('SHOW DATABASES LIKE ?', [database]);
    if (!found.length) {
      await conn.query(`CREATE DATABASE ${database} CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci`);
    }
    await conn.query(`USE ${database}`);
    await conn.query(`CREATE TABLE IF NOT EXISTS schema_migrations (
      name VARCHAR(200) PRIMARY KEY, run_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP)`);
    const [done] = await conn.query('SELECT name FROM schema_migrations');
    const dir = path.join(__dirname, '../migrations');
    for (const f of fs.readdirSync(dir).filter((n) => n.endsWith('.sql')).sort()) {
      if (done.some((d) => d.name === f)) continue;
      await conn.query(fs.readFileSync(path.join(dir, f), 'utf8'));
      await conn.query('INSERT INTO schema_migrations (name) VALUES (?)', [f]);
      console.log(`ran ${f}`);
    }
    console.log(`${database} is up to date`);
  } finally {
    await conn.end();
  }
}

module.exports = { migrate };
if (require.main === module) {
  migrate().catch((e) => { console.error(e.message); process.exit(1); });
}
