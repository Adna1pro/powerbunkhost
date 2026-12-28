// Copies ALL of Firestore into one local file. Only reads; never writes to
// Firebase. The file is also a full backup, so keep it private (it has names
// and phone numbers; data/ is ignored by git).
//
//   export GOOGLE_APPLICATION_CREDENTIALS=~/.powerbunk-keys/admin.json
//   npm run export                     -> data/firestore-<time>.jsonl
//
// It walks every collection and sub-collection it finds, not a fixed list, so
// data nobody remembers is copied too. Sub-collections whose parent document
// was deleted are found as well.
const fs = require('fs');
const path = require('path');
const { initializeApp, applicationDefault } = require('firebase-admin/app');
const {
  getFirestore, Timestamp, GeoPoint, DocumentReference,
} = require('firebase-admin/firestore');

const PROJECT_ID = process.env.FIREBASE_PROJECT_ID || 'powerbunk-7ba9e';
const DATABASE_ID = process.env.FIRESTORE_DATABASE || 'powerbunk';

const isoOf = (ts) =>
  new Date(ts.seconds * 1000).toISOString().slice(0, 19) +
  `.${String(Math.floor(ts.nanoseconds / 1000)).padStart(6, '0')}Z`;

/** Firestore value -> JSON. Special types keep a marker, so none is guessed. */
function encode(v) {
  if (v instanceof Timestamp) return { $time: isoOf(v) };
  if (v instanceof GeoPoint) return { $geo: [v.latitude, v.longitude] };
  if (v instanceof DocumentReference) return { $ref: v.path };
  if (Buffer.isBuffer(v) || v instanceof Uint8Array) return { $bytes: Buffer.from(v).toString('base64') };
  if (typeof v === 'number' && !Number.isFinite(v)) return { $number: String(v) };
  if (Array.isArray(v)) return v.map(encode);
  if (v && typeof v === 'object') {
    if (typeof v.toArray === 'function') return { $vector: v.toArray() };
    return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, encode(x)]));
  }
  return v;
}

async function exportAll(db, outFile) {
  fs.mkdirSync(path.dirname(outFile), { recursive: true });
  const tmp = `${outFile}.part`;
  const out = fs.createWriteStream(tmp, { mode: 0o600 });
  const counts = {};
  let docs = 0;

  async function walk(col) {
    // listDocuments also returns deleted parents that still have children.
    const refs = await col.listDocuments();
    const key = col.path.split('/').filter((_, i) => i % 2 === 0).join('/*/');
    for (let i = 0; i < refs.length; i += 100) {
      const part = refs.slice(i, i + 100);
      for (const snap of await db.getAll(...part)) {
        if (!snap.exists) continue;
        out.write(`${JSON.stringify({
          path: snap.ref.path,
          createTime: isoOf(snap.createTime),
          updateTime: isoOf(snap.updateTime),
          data: encode(snap.data()),
        })}\n`);
        counts[key] = (counts[key] || 0) + 1;
        docs++;
      }
      const subs = await Promise.all(part.map((r) => r.listCollections()));
      for (const c of subs.flat()) await walk(c);
    }
  }

  for (const c of await db.listCollections()) await walk(c);
  // The last line proves the file is complete.
  out.write(`${JSON.stringify({ end: true, docs })}\n`);
  await new Promise((ok, bad) => out.end((e) => (e ? bad(e) : ok())));
  fs.renameSync(tmp, outFile);
  return { counts, docs };
}

module.exports = { exportAll, encode };
if (require.main === module) {
  (async () => {
    initializeApp({
      projectId: PROJECT_ID,
      ...(process.env.FIRESTORE_EMULATOR_HOST ? {} : { credential: applicationDefault() }),
    });
    const stamp = new Date().toISOString().replace(/[:.]/g, '-');
    const file = process.argv[2] || path.join(__dirname, `../data/firestore-${stamp}.jsonl`);
    const { counts, docs } = await exportAll(getFirestore(DATABASE_ID), file);
    console.table(counts);
    console.log(`${docs} documents copied to ${file}`);
  })().catch((e) => { console.error(e); process.exit(1); });
}
