// Loads an exported Firestore file (and the stations file) into MySQL, then
// reads everything back and compares it with the original. It is all one
// transaction: if a single value differs, MySQL is left as it was.
//
//   npm run import -- --firestore data/firestore-….jsonl \
//                     --stations  data/stations.v1.json
//
// Either file can be given alone. Running it again needs --replace, which
// clears those tables first. Once the app has saved something in MySQL it
// refuses, unless you add --discard-app-writes.
const fs = require('fs');
const { isDeepStrictEqual } = require('util');
require('dotenv').config({ quiet: true });
const { createPool, inTransaction } = require('../src/db');
const { TABLES, toColumn, fromColumn } = require('../src/tables');
const { STATION_FIELDS, readStations } = require('../src/stations');

const q = (c) => `\`${c}\``;

/** Reads the export file and checks that it is complete. */
function readExport(file) {
  const lines = fs.readFileSync(file, 'utf8').trimEnd().split('\n').map((l) => JSON.parse(l));
  const last = lines.pop();
  if (!last?.end || last.docs !== lines.length) {
    throw new Error(`${file} is not complete. Run the export again.`);
  }
  return lines;
}

/** {$time: iso} -> iso, at any depth. Other markers stay as they are. */
function plain(v) {
  if (Array.isArray(v)) return v.map(plain);
  if (v && typeof v === 'object') {
    if (typeof v.$time === 'string') return v.$time;
    return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, plain(x)]));
  }
  return v;
}

/** One document as a row, plus the fields that have no column. */
function toRow(doc) {
  for (const [table, t] of Object.entries(TABLES)) {
    const m = t.path.exec(doc.path);
    if (!m) continue;
    const data = plain(doc.data);
    const row = {};
    for (const [name, [col, type, fallback]] of Object.entries(t.fields)) {
      row[col] = toColumn(type, data[name], fallback);
    }
    // The path wins over a copy of the id inside the document.
    t.keys.forEach((k, i) => { row[k] = m[i + 1]; });
    // The document id, repeated inside it by older app versions, is no loss.
    const noColumn = Object.keys(data).filter(
      (k) => !(k in t.fields) && !(k === 'uid' && data[k] === row.uid),
    );
    return { table, row, data, noColumn };
  }
  return null;
}

async function insert(conn, table, rows) {
  if (!rows.length) return;
  const cols = Object.keys(rows[0]);
  for (let i = 0; i < rows.length; i += 500) {
    await conn.query(
      `INSERT INTO ${q(table)} (${cols.map(q)}) VALUES ?`,
      [rows.slice(i, i + 500).map((r) => cols.map((c) => r[c]))],
    );
  }
}

const canon = (v) => (v === undefined ? null : v);

async function importFirestore(conn, docs) {
  const byTable = Object.fromEntries(Object.keys(TABLES).map((t) => [t, []]));
  const report = { rows: {}, archiveOnly: {}, noColumn: {}, addedParents: [] };
  const configs = [];

  for (const d of docs) {
    const cfg = /^app_config\/([^/]+)$/.exec(d.path);
    if (cfg) { configs.push({ name: cfg[1], data: JSON.stringify(plain(d.data)) }); continue; }
    const r = toRow(d);
    if (!r) {
      const key = d.path.split('/').filter((_, i) => i % 2 === 0).join('/*/');
      report.archiveOnly[key] = (report.archiveOnly[key] || 0) + 1;
      continue;
    }
    for (const f of r.noColumn) {
      const key = `${r.table}.${f}`;
      report.noColumn[key] = (report.noColumn[key] || 0) + 1;
    }
    byTable[r.table].push({ ...r, path: d.path });
  }

  // Chargers, vehicles… whose user document does not exist: Firestore allows
  // that, MySQL needs the user. The app fills the profile at the next login.
  const users = new Set(byTable.users.map((r) => r.row.uid));
  for (const rows of Object.values(byTable)) {
    for (const { row } of rows) {
      if (row.user_uid && !users.has(row.user_uid)) {
        users.add(row.user_uid);
        report.addedParents.push(row.user_uid);
      }
    }
  }

  for (const t of Object.keys(TABLES).reverse()) await conn.query(`DELETE FROM ${q(t)}`);
  await conn.query("DELETE FROM app_config WHERE name <> 'stations'");
  await conn.query('DELETE FROM firestore_archive');

  await insert(conn, 'firestore_archive', docs.map((d) => ({
    path: d.path,
    data: JSON.stringify(d.data),
    create_time: d.createTime,
    update_time: d.updateTime,
  })));
  await insert(conn, 'app_config', configs);
  await insert(conn, 'users', byTable.users.map((r) => r.row));
  await insert(conn, 'users', report.addedParents.map((uid) => ({ uid })));
  for (const [t, rows] of Object.entries(byTable)) {
    if (t !== 'users') await insert(conn, t, rows.map((r) => r.row));
    report.rows[t] = rows.length;
  }
  report.rows.app_config = configs.length;

  await verifyFirestore(conn, docs, byTable, report);
  return report;
}

/** Reads every row back and compares every field with the export. */
async function verifyFirestore(conn, docs, byTable, report) {
  const wrong = [];
  const [archive] = await conn.query('SELECT path, data FROM firestore_archive');
  const kept = new Map(archive.map((a) => [a.path, a.data]));
  if (kept.size !== docs.length) wrong.push(`archive has ${kept.size} of ${docs.length} documents`);
  for (const d of docs) {
    if (!isDeepStrictEqual(kept.get(d.path), d.data)) wrong.push(`archive ${d.path}`);
  }

  for (const [table, want] of Object.entries(byTable)) {
    const t = TABLES[table];
    const primary = t.primary || t.keys;
    const keyOf = (r) => JSON.stringify(primary.map((k) => r[k]));
    const [rows] = await conn.query(`SELECT * FROM ${q(table)}`);
    const extra = table === 'users' ? report.addedParents.length : 0;
    if (rows.length !== want.length + extra) {
      wrong.push(`${table} has ${rows.length} rows, expected ${want.length + extra}`);
    }
    const found = new Map(rows.map((r) => [keyOf(r), r]));
    for (const { row, data, path } of want) {
      const got = found.get(keyOf(row));
      if (!got) { wrong.push(`${path}: missing`); continue; }
      for (const [name, [col, type, fallback]] of Object.entries(t.fields)) {
        const before = data[name] ?? canon(fallback);
        if (!isDeepStrictEqual(fromColumn(type, got[col]), before)) wrong.push(`${path}: ${name}`);
      }
    }
  }
  if (wrong.length) {
    throw new Error(`Nothing was imported. ${wrong.length} differences, first ones:\n  ${wrong.slice(0, 20).join('\n  ')}`);
  }
}

async function importStations(conn, file) {
  const { fields, rows, ...meta } = JSON.parse(fs.readFileSync(file, 'utf8'));
  const unknown = fields.filter((f) => !STATION_FIELDS[f]);
  if (unknown.length) throw new Error(`stations file has new fields: ${unknown}`);

  await conn.query('DELETE FROM stations');
  await insert(conn, 'stations', rows.map((r, position) => ({
    position,
    ...Object.fromEntries(fields.map((f, i) => [
      STATION_FIELDS[f], f === 'connectors' ? JSON.stringify(canon(r[i])) : canon(r[i]),
    ])),
  })));
  await conn.query("REPLACE INTO app_config (name, data) VALUES ('stations', ?)", [
    JSON.stringify({ ...meta, fields }),
  ]);

  const back = await readStations(conn, fields);
  const bad = rows.findIndex((r, i) => !isDeepStrictEqual(
    fields.map((_, j) => canon(r[j])), back[i],
  ));
  if (back.length !== rows.length || bad >= 0) {
    throw new Error(`Nothing was imported. Stations differ at row ${bad}`);
  }
  return rows.length;
}

async function run(pool, { firestore, stations, replace, discard }) {
  const docs = firestore ? readExport(firestore) : null;
  return inTransaction(pool, async (conn) => {
    const [[state]] = await conn.query('SELECT * FROM import_state WHERE id = 1 FOR UPDATE');
    const [[n]] = await conn.query(
      'SELECT (SELECT COUNT(*) FROM users) + (SELECT COUNT(*) FROM firestore_archive) AS fs, (SELECT COUNT(*) FROM stations) AS st',
    );
    if (docs && state.has_app_writes && !discard) {
      throw new Error('The app has already saved data in MySQL. Importing now would delete it. '
        + 'If that data is only from testing, add --replace --discard-app-writes.');
    }
    if (((docs && n.fs) || (stations && n.st)) && !replace) {
      throw new Error('MySQL already has data. Add --replace to load it again.');
    }
    const out = {};
    if (docs) {
      out.firestore = await importFirestore(conn, docs);
      await conn.query('UPDATE import_state SET imported_at = UTC_TIMESTAMP(6), has_app_writes = FALSE');
    }
    if (stations) out.stations = await importStations(conn, stations);
    return out;
  });
}

module.exports = { run };
if (require.main === module) {
  const { values } = require('util').parseArgs({
    options: {
      firestore: { type: 'string' },
      stations: { type: 'string' },
      replace: { type: 'boolean' },
      'discard-app-writes': { type: 'boolean' },
    },
  });
  if (!values.firestore && !values.stations) {
    console.error('Give --firestore <file> and/or --stations <file>');
    process.exit(1);
  }
  const pool = createPool();
  run(pool, { ...values, discard: values['discard-app-writes'] })
    .then(({ firestore: f, stations }) => {
      if (f) {
        console.table(f.rows);
        const show = (title, o) => Object.keys(o).length && console.log(title, o);
        show('Kept only in firestore_archive (the app does not use these):', f.archiveOnly);
        show('Fields kept only in firestore_archive:', f.noColumn);
        if (f.addedParents.length) {
          console.log(`Empty user rows added for ${f.addedParents.length} ids whose profile document does not exist`);
        }
      }
      if (stations) console.log(`${stations} stations`);
      console.log('Checked: every value in MySQL matches the original.');
    })
    .catch((e) => { console.error(e.message); process.exitCode = 1; })
    .finally(() => pool.end());
}
