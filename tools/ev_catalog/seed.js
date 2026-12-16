// Uploads ev_models.json to Firestore and raises the catalog version so
// phones download the new list.
//
//   npm install
//   export GOOGLE_APPLICATION_CREDENTIALS=/path/to/service-account.json
//   node seed.js            # dry run: only prints what it would do
//   node seed.js --write    # really writes to Firestore
//
// Safe to run again: each model is written to its own fixed document id
// with merge, so nothing is duplicated and fields the admin added later
// are kept. Models deleted from the JSON are NOT deleted online.

const fs = require('fs');
const path = require('path');
const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

const PROJECT_ID = 'powerbunk-7ba9e';
const DATABASE_ID = 'powerbunk'; // our database is not "(default)"
const write = process.argv.includes('--write');

const rows = JSON.parse(
  fs.readFileSync(path.join(__dirname, 'ev_models.json'), 'utf8'),
);

// Basic checks before touching Firestore.
const ids = new Set();
for (const r of rows) {
  if (!r.id || !r.type || !r.brand || !r.model) {
    throw new Error(`Bad row: ${JSON.stringify(r)}`);
  }
  if (ids.has(r.id)) throw new Error(`Duplicate id ${r.id}`);
  ids.add(r.id);
}
console.log(`${rows.length} models in ev_models.json`);

async function main() {
  if (!write) {
    console.log('Dry run. Nothing written. Add --write to upload.');
    console.log('First model:', rows[0]);
    return;
  }
  initializeApp({ credential: applicationDefault(), projectId: PROJECT_ID });
  const db = getFirestore(DATABASE_ID);

  // Firestore allows 500 writes per batch.
  for (let i = 0; i < rows.length; i += 400) {
    const batch = db.batch();
    for (const { id, ...data } of rows.slice(i, i + 400)) {
      batch.set(
        db.collection('ev_models').doc(id),
        { ...data, updatedAt: FieldValue.serverTimestamp() },
        { merge: true },
      );
    }
    await batch.commit();
    console.log(`wrote ${Math.min(i + 400, rows.length)} / ${rows.length}`);
  }

  // A new version number makes every phone download the list once.
  const version = Math.floor(Date.now() / 1000);
  await db.doc('app_config/ev_catalog').set({ version }, { merge: true });
  console.log(`catalog version is now ${version}`);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
