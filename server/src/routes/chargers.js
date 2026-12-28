// A host's own chargers. Mirrors the checks in firestore.rules: the host may
// send a charger for review, never approve it.
const { Router } = require('express');
const { inTransaction } = require('../db');
const { toDoc, toColumn, TABLES } = require('../tables');
const { ensureRow } = require('./me');
const {
  bad, notFound, denied, str, num, bool, oneOf, map, newId,
} = require('../http');

const KINDS = ['homeSocket', 'acCharger', 'portable', 'dcFast', 'evCharger'];

/** What it is and where it is (the first half of the answers). */
function basicsOf(b) {
  map(b, 'basics');
  return {
    kind: oneOf(b.kind, 'kind', KINDS),
    property: oneOf(b.property, 'property', ['individual', 'commercial']),
    lat: num(b.lat, 'lat', -90, 90),
    lng: num(b.lng, 'lng', -180, 180),
    addressTitle: str(b.addressTitle, 'addressTitle', 500),
    addressSubtitle: str(b.addressSubtitle, 'addressSubtitle', 500),
    locality: str(b.locality, 'locality', 255),
  };
}

module.exports = (pool) => {
  const r = Router();

  /** Runs change(conn, charger) with the host's charger locked. */
  const withCharger = (req, change) => inTransaction(pool, async (conn) => {
    const [[c]] = await conn.query(
      'SELECT * FROM chargers WHERE id = ? AND user_uid = ? FOR UPDATE', [req.params.id, req.uid],
    );
    if (!c) throw notFound();
    return change(conn, c);
  });

  /** Updates by app field name, e.g. { addressTitle: '…' }. */
  async function update(conn, id, values) {
    const f = TABLES.chargers.fields;
    const names = Object.keys(values);
    await conn.query(
      `UPDATE chargers SET ${names.map((n) => `${f[n][0]} = ?`)} WHERE id = ?`,
      [...names.map((n) => toColumn(f[n][1], values[n])), id],
    );
    // Drivers only see approved, live chargers.
    await conn.query(
      `DELETE p FROM public_chargers p JOIN chargers c ON c.id = p.id
       WHERE c.id = ? AND NOT (c.status = 'approved' AND c.live)`, [id],
    );
  }

  /** 1 for the first of this kind in this locality, then 2, 3… */
  async function nextSeq(conn, uid, { kind, locality }, exceptId = '') {
    const [rows] = await conn.query(
      'SELECT seq, locality FROM chargers WHERE user_uid = ? AND kind = ? AND id <> ?', [uid, kind, exceptId],
    );
    const same = rows.filter((x) => x.locality.toLowerCase() === locality.toLowerCase());
    return same.reduce((m, x) => Math.max(m, x.seq), 0) + 1;
  }
  const seqFor = (conn, c, next) => (
    c.kind !== next.kind || c.locality.toLowerCase() !== next.locality.toLowerCase()
      ? nextSeq(conn, c.user_uid, next, c.id)
      : c.seq);

  /** Only these can go (back) to review; the team closed the others. */
  function mayReview(c) {
    if (!['draft', 'needs_changes', 'approved', 'under_review'].includes(c.status)) {
      throw denied('This charger was closed by the Powerbunk team');
    }
  }

  r.get('/', async (req, res) => {
    const [rows] = await pool.query(
      'SELECT * FROM chargers WHERE user_uid = ? ORDER BY created_at, id', [req.uid],
    );
    res.json(rows.map((x) => toDoc('chargers', x)));
  });
  r.get('/:id', async (req, res) => {
    const [[row]] = await pool.query(
      'SELECT * FROM chargers WHERE id = ? AND user_uid = ?', [req.params.id, req.uid],
    );
    if (!row) throw notFound();
    res.json(toDoc('chargers', row));
  });

  r.post('/', async (req, res) => {
    const b = basicsOf(req.body?.basics);
    const n = map(req.body?.notification, 'notification');
    const title = str(n.title, 'title', 200, { required: true });
    const body = str(n.body, 'body', 500);
    const id = newId();
    const doc = await inTransaction(pool, async (conn) => {
      await ensureRow(conn, req.uid);
      // Lock the user, so two chargers added at once don't get one number.
      await conn.query('SELECT uid FROM users WHERE uid = ? FOR UPDATE', [req.uid]);
      const seq = await nextSeq(conn, req.uid, b);
      await conn.query(
        `INSERT INTO chargers (id, user_uid, kind, property, lat, lng, address_title,
           address_subtitle, locality, seq, photo_urls, created_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, '[]', UTC_TIMESTAMP(6))`,
        [id, req.uid, b.kind, b.property, b.lat, b.lng, b.addressTitle, b.addressSubtitle, b.locality, seq],
      );
      await conn.query(
        `INSERT INTO notifications (id, user_uid, type, title, body, charger_id, created_at)
         VALUES (?, ?, 'chargerAdded', ?, ?, ?, UTC_TIMESTAMP(6))`,
        [newId(), req.uid, title, body, id],
      );
      const [[row]] = await conn.query('SELECT * FROM chargers WHERE id = ?', [id]);
      return toDoc('chargers', row);
    });
    res.status(201).json(doc);
  });

  r.put('/:id/name', async (req, res) => {
    const name = str(req.body?.name, 'name', 255).trim();
    await withCharger(req, (conn, c) => update(conn, c.id, { customName: name || null }));
    res.status(204).end();
  });

  // First half of a change. A charger that was already sent keeps what
  // drivers see; the new answers wait in "draft".
  r.post('/:id/change', async (req, res) => {
    const next = basicsOf(req.body?.basics);
    const details = req.body.details == null ? null : map(req.body.details, 'details');
    await withCharger(req, async (conn, c) => {
      if (c.details_version >= 2) {
        return update(conn, c.id, { draft: { ...next, ...(details ? { details } : {}) } });
      }
      const critical = c.kind !== next.kind
        || Math.abs(c.lat - next.lat) > 1e-6 || Math.abs(c.lng - next.lng) > 1e-6;
      if (critical) mayReview(c);
      return update(conn, c.id, {
        ...next,
        seq: await seqFor(conn, c, next),
        details: details ?? {},
        ...(critical ? { status: 'under_review' } : {}),
      });
    });
    res.status(204).end();
  });

  r.put('/:id/draft/details', async (req, res) => {
    const details = map(req.body?.details, 'details');
    await withCharger(req, (conn, c) => update(conn, c.id, { draft: { ...c.draft, details } }));
    res.status(204).end();
  });
  r.delete('/:id/draft', async (req, res) => {
    await withCharger(req, (conn, c) => update(conn, c.id, { draft: null }));
    res.status(204).end();
  });

  // Sends a change: everything at once, and back to review.
  r.post('/:id/draft/submit', async (req, res) => {
    const details = map(req.body?.details, 'details');
    await withCharger(req, async (conn, c) => {
      if (!c.draft?.kind) throw bad('There is no change to send');
      mayReview(c);
      const next = basicsOf(c.draft);
      await update(conn, c.id, {
        ...next,
        seq: await seqFor(conn, c, next),
        details,
        detailsVersion: 2,
        status: 'under_review',
        draft: null,
        notifiedStage: null,
      });
    });
    res.status(204).end();
  });

  // The details of a new charger. submit = send them to the team.
  r.put('/:id/details', async (req, res) => {
    const details = map(req.body?.details, 'details');
    await withCharger(req, (conn, c) => {
      if (!req.body.submit) return update(conn, c.id, { details });
      mayReview(c);
      return update(conn, c.id, {
        details, detailsVersion: 2, status: 'under_review', notifiedStage: null,
      });
    });
    res.status(204).end();
  });

  r.put('/:id/live', async (req, res) => {
    const live = bool(req.body?.live, 'live');
    await withCharger(req, (conn, c) => {
      if (c.status !== 'approved' || c.details_version !== 2) {
        throw denied('Only a verified charger can go live');
      }
      return update(conn, c.id, { live });
    });
    res.status(204).end();
  });

  /** Edits the single charger inside details. */
  const patchDetails = (req, change) => withCharger(req, (conn, c) => {
    const list = c.details?.chargers;
    if (!Array.isArray(list) || !list.length) throw bad('No details saved for this charger');
    const chargers = [change(list[0]), ...list.slice(1)];
    return update(conn, c.id, { details: { ...c.details, chargers } });
  });
  r.put('/:id/price', async (req, res) => {
    const price = num(req.body?.price, 'price', 0, 100000, { int: true });
    await patchDetails(req, (c) => ({ ...c, price }));
    res.status(204).end();
  });
  r.put('/:id/guns/:gunId', async (req, res) => {
    const inService = bool(req.body?.inService, 'inService');
    await patchDetails(req, (c) => ({
      ...c,
      guns: (c.guns || []).map((g) => (g.id === req.params.gunId ? { ...g, inService } : g)),
    }));
    res.status(204).end();
  });

  // Tells the host once about each stage. A verified charger goes live.
  r.post('/:id/announce', async (req, res) => {
    const b = req.body ?? {};
    const stage = oneOf(b.stage, 'stage', ['addDetails', 'live', 'changesNeeded', 'rejected']);
    const type = oneOf(b.type, 'type', ['chargerApproved', 'chargerLive', 'changesNeeded', 'info']);
    const title = str(b.title, 'title', 200, { required: true });
    const body = str(b.body, 'body', 1000);
    await withCharger(req, async (conn, c) => {
      if (c.notified_stage === stage) return; // another phone was first
      const verified = c.status === 'approved' && c.details_version === 2;
      if (stage === 'live' && !verified) throw denied('This charger is not verified');
      await update(conn, c.id, { notifiedStage: stage, ...(stage === 'live' ? { live: true } : {}) });
      await conn.query(
        `INSERT INTO notifications (id, user_uid, type, title, body, charger_id, created_at)
         VALUES (?, ?, ?, ?, ?, ?, UTC_TIMESTAMP(6))`,
        [newId(), req.uid, type, title, body, c.id],
      );
    });
    res.status(204).end();
  });

  async function remove(conn, uid, id) {
    const only = id ? ' AND id = ?' : '';
    const args = id ? [uid, id] : [uid];
    await conn.query(`DELETE FROM public_chargers WHERE host_uid = ?${only}`, args);
    await conn.query(`DELETE FROM chargers WHERE user_uid = ?${only}`, args);
  }
  r.delete('/', async (req, res) => {
    await inTransaction(pool, (conn) => remove(conn, req.uid));
    res.status(204).end();
  });
  r.delete('/:id', async (req, res) => {
    await inTransaction(pool, async (conn) => {
      await remove(conn, req.uid, req.params.id);
      await conn.query(
        'DELETE FROM notifications WHERE user_uid = ? AND charger_id = ?', [req.uid, req.params.id],
      );
    });
    res.status(204).end();
  });
  return r;
};
