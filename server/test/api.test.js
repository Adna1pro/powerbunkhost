// Needs a local MySQL (see README). Uses its own database, powerbunk_test,
// which it deletes and creates again on every run.
const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const os = require('os');
const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '../.env'), quiet: true });
process.env.DB_NAME = 'powerbunk_test';
const { createPool } = require('../src/db');
const { createApp } = require('../src/app');
const { migrate } = require('../scripts/migrate');
const { run } = require('../scripts/import');

let pool; let server; let base;

before(async () => {
  const admin = createPool({ database: undefined });
  await admin.query('DROP DATABASE IF EXISTS powerbunk_test');
  await admin.end();
  await migrate();
  pool = createPool();
  // In tests the token is simply the uid.
  const verifyToken = async (t) => {
    if (t === 'forged') throw new Error('bad token');
    return { uid: t };
  };
  server = createApp({ pool, verifyToken, ratePerMinute: 100000 }).listen(0);
  base = `http://127.0.0.1:${server.address().port}`;
});
after(async () => { server?.close(); await pool?.end(); });

async function call(uid, method, url, body) {
  const res = await fetch(base + url, {
    method,
    headers: { 'content-type': 'application/json', ...(uid ? { authorization: `Bearer ${uid}` } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  return { status: res.status, body: text ? JSON.parse(text) : null };
}
const ok = async (...a) => {
  const r = await call(...a);
  assert.ok(r.status < 300, `${a[1]} ${a[2]}: ${r.status} ${JSON.stringify(r.body)}`);
  return r.body;
};
const fails = async (status, ...a) => assert.equal((await call(...a)).status, status, `${a[1]} ${a[2]}`);

const basics = {
  kind: 'acCharger', property: 'individual', lat: 13.0001234567, lng: 80.2, addressTitle: 'Home', addressSubtitle: 'Chennai', locality: 'Velachery',
};
const news = { title: 'Charger added', body: 'Your AC Charger in Velachery is added.' };
const details = { chargers: [{ p1: 'wallbox', price: 15, guns: [{ id: 'g1', connector: 'type2', inService: true }] }], common: { mode: 'set' } };
const pub = { name: 'Charger', address: 'Chennai', plugs: ['Type 2'], guns: 1, price: 15, accepting: true, busy: false, hours: null };

/** A charger that is approved, verified and live. */
async function liveCharger(host) {
  const c = await ok(host, 'POST', '/v1/me/chargers', { basics, notification: news });
  await ok(host, 'PUT', `/v1/me/chargers/${c.id}/details`, { details, submit: true });
  await pool.query("INSERT IGNORE INTO admins (uid, active) VALUES ('team', TRUE)");
  await ok('team', 'POST', `/v1/admin/chargers/${c.id}/review`, { status: 'approved' });
  await ok(host, 'POST', `/v1/me/chargers/${c.id}/announce`, { stage: 'live', type: 'chargerLive', title: 'Live', body: '' });
  await ok(host, 'PUT', `/v1/public-chargers/${c.id}`, pub);
  return c.id;
}

test('no sign-in or a forged one is refused; public lists are open', async () => {
  await fails(401, null, 'GET', '/v1/me');
  await fails(401, 'forged', 'GET', '/v1/me');
  assert.deepEqual(await ok(null, 'GET', '/v1/ev-models/version'), { version: 0 });
});

test('profile: created once, blanks filled, typed values kept', async () => {
  assert.equal(await ok('u1', 'GET', '/v1/me'), null);
  let u = await ok('u1', 'POST', '/v1/me/sync', { name: 'Asha', email: '' });
  assert.equal(u.accepting, true);
  assert.equal((await ok('u1', 'GET', '/v1/me/notifications')).length, 1);
  u = await ok('u1', 'POST', '/v1/me/sync', { name: 'Other', email: 'a@example.com' });
  assert.equal(u.name, 'Asha');
  assert.equal(u.email, 'a@example.com');
  assert.equal((await ok('u1', 'GET', '/v1/me/notifications')).length, 0);
  await ok('u1', 'PUT', '/v1/me/phone', { phone: '+919876543210' });
  u = await ok('u1', 'GET', '/v1/me');
  assert.equal(u.phone, '+919876543210');
  assert.equal(u.phoneVerified, false);
  assert.match(u.updatedAt, /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{6}Z$/);
});

test('charger: host cannot approve or go live alone, and others cannot touch it', async () => {
  const c = await ok('h1', 'POST', '/v1/me/chargers', { basics, notification: news });
  assert.equal(c.status, 'under_review');
  assert.equal(c.lat, basics.lat);
  const second = await ok('h1', 'POST', '/v1/me/chargers', { basics: { ...basics, locality: 'VELACHERY' }, notification: news });
  assert.equal(second.seq, 2);
  await fails(403, 'h1', 'PUT', `/v1/me/chargers/${c.id}/live`, { live: true });
  await fails(403, 'h1', 'POST', `/v1/me/chargers/${c.id}/announce`, { stage: 'live', type: 'chargerLive', title: 'x' });
  await fails(403, 'h1', 'POST', `/v1/admin/chargers/${c.id}/review`, { status: 'approved' });
  await fails(403, 'h1', 'PUT', `/v1/public-chargers/${c.id}`, pub);
  await fails(404, 'h2', 'GET', `/v1/me/chargers/${c.id}`);
  await fails(404, 'h2', 'PUT', `/v1/me/chargers/${c.id}/name`, { name: 'mine' });
});

test('a sent charger keeps its details until a change is sent, then leaves the map', async () => {
  const id = await liveCharger('h3');
  assert.equal((await ok('d1', 'GET', '/v1/public-chargers')).filter((p) => p.id === id).length, 1);
  await ok('h3', 'PUT', `/v1/me/chargers/${id}/price`, { price: 20 });
  await ok('h3', 'PUT', `/v1/me/chargers/${id}/guns/g1`, { inService: false });
  await ok('h3', 'POST', `/v1/me/chargers/${id}/change`, { basics: { ...basics, locality: 'Adyar' }, details });
  let c = await ok('h3', 'GET', `/v1/me/chargers/${id}`);
  assert.equal(c.locality, 'Velachery');
  assert.equal(c.draft.locality, 'Adyar');
  assert.equal(c.details.chargers[0].price, 20);
  assert.equal(c.details.chargers[0].guns[0].inService, false);
  assert.equal(c.status, 'approved');
  await ok('h3', 'POST', `/v1/me/chargers/${id}/draft/submit`, { details });
  c = await ok('h3', 'GET', `/v1/me/chargers/${id}`);
  assert.equal(c.locality, 'Adyar');
  assert.equal(c.draft, null);
  assert.equal(c.status, 'under_review');
  assert.equal(c.notifiedStage, null);
  assert.equal((await ok('d1', 'GET', '/v1/public-chargers')).filter((p) => p.id === id).length, 0);
});

test('the team can reject and suspend with a note, and a closed charger stays closed', async () => {
  const id = await liveCharger('h4');
  await fails(400, 'team', 'POST', `/v1/admin/chargers/${id}/review`, { status: 'suspended' });
  await ok('team', 'POST', `/v1/admin/chargers/${id}/review`, { status: 'suspended', note: 'Unsafe wiring' });
  assert.equal((await ok('h4', 'GET', `/v1/me/chargers/${id}`)).reviewNote, 'Unsafe wiring');
  await fails(403, 'h4', 'PUT', `/v1/me/chargers/${id}/details`, { details, submit: true });
  await fails(403, 'team', 'POST', `/v1/admin/chargers/${id}/review`, { status: 'rejected', note: 'x' });
});

test('requests: only to a live charger, each side does only its part', async () => {
  const id = await liveCharger('h5');
  const send = { chargerId: id, driverName: 'D', driverPhone: '+91', vehicle: '', plugs: [], etaMin: 5, note: '' };
  await fails(403, 'h5', 'POST', '/v1/requests', send);
  await fails(403, 'd5', 'POST', '/v1/requests', { ...send, chargerId: 'nope' });
  const r = await ok('d5', 'POST', '/v1/requests', send);
  assert.equal(await ok('stranger', 'GET', `/v1/requests/${r.id}`), null);
  await fails(404, 'stranger', 'POST', `/v1/requests/${r.id}/status`, { status: 'accepted' });
  await fails(403, 'd5', 'POST', `/v1/requests/${r.id}/status`, { status: 'accepted' });
  await fails(403, 'h5', 'POST', `/v1/requests/${r.id}/status`, { status: 'done' });
  await ok('h5', 'POST', `/v1/requests/${r.id}/status`, { status: 'accepted', hostPhone: '+9198' });
  await ok('h5', 'POST', `/v1/requests/${r.id}/status`, { status: 'done', amount: 300 });
  await fails(403, 'd5', 'POST', `/v1/requests/${r.id}/status`, { status: 'cancelled' });
  const [mine] = await ok('d5', 'GET', '/v1/requests/mine');
  assert.deepEqual([mine.status, mine.amount, mine.price, mine.hostUid, mine.hostPhone], ['done', 300, 15, 'h5', '+9198']);
  assert.equal((await ok('h5', 'GET', '/v1/requests/hosting')).length, 1);
  await fails(403, 'h5', 'POST', `/v1/requests/${r.id}/status`, { status: 'declined' });
  // A host who blocks a driver ends the request they had accepted.
  const r2 = await ok('d5', 'POST', '/v1/requests', send);
  await ok('h5', 'POST', `/v1/requests/${r2.id}/status`, { status: 'accepted', hostPhone: '+9198' });
  await ok('h5', 'POST', `/v1/requests/${r2.id}/status`, { status: 'declined' });
});

test('views are counted once a day and never for the host', async () => {
  const id = await liveCharger('h6');
  for (let i = 0; i < 2; i++) await ok('d6', 'POST', `/v1/public-chargers/${id}/events`, { kind: 'view', day: '20261229' });
  await fails(403, 'h6', 'POST', `/v1/public-chargers/${id}/events`, { kind: 'view', day: '20261229' });
  assert.deepEqual(await ok('h6', 'GET', `/v1/me/engagement?ids=${id}`), { view: 1, directions: 0, save: 0 });
  assert.equal((await ok('d6', 'GET', `/v1/me/engagement?ids=${id}`)).view, 0);
});

test('vehicles, saved stations, logged charges and reports', async () => {
  const v = { type: 'car', brand: 'Tata', model: 'Nexon EV', plugs: ['CCS2'] };
  const a = await ok('g1', 'POST', '/v1/me/vehicles', v);
  await ok('g1', 'POST', '/v1/me/vehicles', v);
  let list = await ok('g1', 'GET', '/v1/me/vehicles');
  assert.deepEqual(list.map((x) => x.active), [false, true]);
  await ok('g1', 'PUT', '/v1/me/vehicles/active', { id: a.id });
  list = await ok('g1', 'GET', '/v1/me/vehicles');
  assert.deepEqual(list.map((x) => x.active), [true, false]);
  await ok('g1', 'PUT', '/v1/me/vehicles/active', { id: null });
  assert.ok((await ok('g1', 'GET', '/v1/me/vehicles')).every((x) => !x.active));

  const url = `/v1/me/saved/${encodeURIComponent('osm_n1/ä')}`;
  await ok('g1', 'PUT', url, { name: 'S', address: '', lat: 13, lng: 80, tag: 'Home', label: '' });
  await fails(400, 'g1', 'PATCH', url, { tag: 'Beach' });
  await ok('g1', 'PATCH', url, { tag: null, label: 'near mall' });
  const [s] = await ok('g1', 'GET', '/v1/me/saved');
  assert.deepEqual([s.id, s.tag, s.label], ['osm_n1/ä', null, 'near mall']);

  await fails(400, 'g1', 'POST', '/v1/me/sessions', { kwh: 0, cost: 1, name: '' });
  await ok('g1', 'POST', '/v1/me/sessions', { kwh: 7.25, cost: 100, name: 'Mall' });
  assert.equal((await ok('g1', 'GET', '/v1/me/sessions'))[0].kwh, 7.25);

  const rep = { stationId: 'ocm_1', stationName: 'S', source: 'ocm', lat: 1, lng: 2, reason: 'closed', note: '' };
  await ok('g1', 'POST', '/v1/me/reports', rep);
  await fails(409, 'g1', 'POST', '/v1/me/reports', rep);
});

test('delete account removes everything of that person only', async () => {
  const id = await liveCharger('gone');
  await pool.query("INSERT INTO firestore_archive (path, data) VALUES ('users/gone', '{}'), ('users/gone/vehicles/x', '{}'), ('users/gone2', '{}')");
  await ok('gone', 'DELETE', '/v1/me/chargers');
  await ok('gone', 'DELETE', '/v1/me');
  assert.equal(await ok('gone', 'GET', '/v1/me'), null);
  assert.deepEqual(await ok('gone', 'GET', '/v1/me/notifications'), []);
  assert.ok(!(await ok('d1', 'GET', '/v1/public-chargers')).some((p) => p.id === id));
  const [left] = await pool.query("SELECT path FROM firestore_archive WHERE path LIKE 'users/gone%'");
  assert.deepEqual(left.map((x) => x.path), ['users/gone2']);
});

test('delete account keeps the other side\'s history without personal data', async () => {
  const id = await liveCharger('h7');
  const send = { chargerId: id, driverName: 'Dev', driverPhone: '+9177', vehicle: 'KA01', plugs: [], etaMin: 5, note: 'n' };
  const a = await ok('d7', 'POST', '/v1/requests', send);
  await ok('h7', 'POST', `/v1/requests/${a.id}/status`, { status: 'accepted', hostPhone: '+9166' });
  await ok('h7', 'POST', `/v1/requests/${a.id}/status`, { status: 'done', amount: 250 });
  await ok('d7', 'POST', '/v1/requests', send);
  await ok('d7', 'POST', '/v1/me/reports', { stationId: 'x', stationName: 'S', reason: 'closed' });
  await pool.query("INSERT INTO firestore_archive (path, data) VALUES ('requests/z', '{\"driverUid\":\"d7\"}'), ('requests/y', '{\"driverUid\":\"other\"}')");
  await ok('d7', 'DELETE', '/v1/me');
  const left = await ok('h7', 'GET', '/v1/requests/hosting');
  assert.deepEqual(left.map((r) => r.status).sort(), ['cancelled', 'done']);
  assert.equal(left.find((r) => r.status === 'done').amount, 250);
  assert.ok(!/Dev|9177|KA01|d7/.test(JSON.stringify(left)));
  assert.equal(await count('reports WHERE uid = \'d7\''), 0);
  assert.equal(await count("firestore_archive WHERE path IN ('requests/z', 'requests/y')"), 1);

  const b = await ok('d8', 'POST', '/v1/requests', send);
  await ok('h7', 'DELETE', '/v1/me');
  const [mine] = await ok('d8', 'GET', '/v1/requests/mine');
  assert.deepEqual([mine.id, mine.status, mine.hostUid, mine.lat], [b.id, 'cancelled', '', null]);
});

test('a block stops requests both ways; terms are remembered', async () => {
  const id = await liveCharger('h9');
  const send = { chargerId: id, driverName: '', driverPhone: '', vehicle: '', plugs: [], etaMin: 0, note: '' };
  for (const [who, other] of [['h9', 'd9'], ['d9', 'h9']]) {
    await ok(who, 'PUT', `/v1/me/blocked/${other}`);
    assert.equal((await ok(who, 'GET', '/v1/me/blocked'))[0].id, other);
    await fails(403, 'd9', 'POST', '/v1/requests', send);
    await ok(who, 'DELETE', `/v1/me/blocked/${other}`);
  }
  await ok('d9', 'POST', '/v1/requests', send);
  await ok('d9', 'PUT', '/v1/me/terms');
  assert.ok((await ok('d9', 'GET', '/v1/me')).termsAcceptedAt);
  assert.deepEqual(await ok(null, 'GET', '/v1/app-version'), {});
});

// ---------- import ----------

const time = { $time: '2026-12-08T05:06:07.123456Z' };
const doc = (p, data) => ({ path: p, createTime: time.$time, updateTime: time.$time, data });
const DOCS = [
  doc('users/Abc', { uid: 'Abc', phone: '+91', name: 'தமிழ் 🔌', createdAt: time, oldField: 1 }),
  doc('users/abc', { name: 'other case' }),
  doc('users/Abc/chargers/c1', { kind: 'dcFast', lat: 13.123456789012345, lng: 80, status: 'approved', details: { chargers: [{ price: 12.5 }], at: time }, photoUrls: [], createdAt: time }),
  doc('users/nobody/vehicles/v1', { type: 'car', brand: 'Tata', model: 'X', plugs: ['CCS2'], active: true, addedAt: time }),
  doc('public_chargers/c1/events/Abc_20261228_view', { uid: 'Abc', day: '20261228', kind: 'view', at: time }),
  doc('users/Abc/blocked/abc', { blockedAt: time }),
  doc('app_config/ev_catalog', { version: 7 }),
  doc('forgotten/x', { place: { $geo: [1, 2] } }),
];
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'pb-'));
function exportFile(docs, end = docs.length) {
  const f = path.join(tmp, `${Math.random()}.jsonl`);
  fs.writeFileSync(f, `${[...docs, { end: true, docs: end }].map((d) => JSON.stringify(d)).join('\n')}\n`);
  return f;
}
const count = async (t) => (await pool.query(`SELECT COUNT(*) AS n FROM ${t}`))[0][0].n;

test('import refuses to delete what the app saved, a cut-off file, and lost values', async () => {
  await assert.rejects(run(pool, { firestore: exportFile(DOCS), replace: true }), /already saved data/);
  await assert.rejects(run(pool, { firestore: exportFile(DOCS, 99) }), /not complete/);
  const before = await count('users');
  // MySQL would round this whole-number column: it must stop, not round.
  const lossy = [...DOCS, doc('requests/r1', { price: 12.5 })];
  await assert.rejects(run(pool, { firestore: exportFile(lossy), replace: true, discard: true }), /requests\/r1: price/);
  assert.equal(await count('users'), before);
});

test('import keeps every value, unknown collections and orphans included', async () => {
  const { firestore: rep } = await run(pool, { firestore: exportFile(DOCS), replace: true, discard: true });
  assert.deepEqual(rep.archiveOnly, { forgotten: 1 });
  assert.deepEqual(rep.noColumn, { 'users.oldField': 1 });
  assert.deepEqual(rep.addedParents, ['nobody']);
  assert.equal(await count('firestore_archive'), DOCS.length);
  const u = await ok('Abc', 'GET', '/v1/me');
  assert.equal(u.name, 'தமிழ் 🔌');
  assert.equal(u.createdAt, time.$time);
  assert.equal((await ok('abc', 'GET', '/v1/me')).name, 'other case');
  assert.equal((await ok('nobody', 'GET', '/v1/me/vehicles'))[0].brand, 'Tata');
  const [c] = await ok('Abc', 'GET', '/v1/me/chargers');
  assert.equal(c.lat, 13.123456789012345);
  assert.equal(c.details.at, time.$time);
  assert.deepEqual(await ok(null, 'GET', '/v1/ev-models/version'), { version: 7 });
  await assert.rejects(run(pool, { firestore: exportFile(DOCS) }), /--replace/);
});

test('the stations file comes back the same as it went in', async () => {
  const file = {
    version: 5, generated: 'x', count: 2, attribution: 'OCM',
    fields: ['id', 'lat', 'lng', 'name', 'address', 'connectors', 'ports', 'kwMax', 'operator', 'src', 'unverified'],
    rows: [
      ['ocm_2', 13.1, 80.123456, 'B', '', ['CCS2'], 2, 7.4, null, 'ocm', 0],
      ['ocm_1', 13, 80, 'A', 'x', [], 0, null, 'Tata', 'pbin', 1],
    ],
  };
  const f = path.join(tmp, 's.json');
  fs.writeFileSync(f, JSON.stringify(file));
  await run(pool, { stations: f });
  assert.deepEqual(await ok(null, 'GET', '/v1/stations/stations.v1.json'), file);
  assert.equal((await ok(null, 'GET', '/v1/stations/version.json')).version, 5);
});
