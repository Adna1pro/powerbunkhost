// The signed-in person: profile, notifications, vehicles, saved stations and
// logged charges. Everything here is limited to req.uid.
const { Router } = require('express');
const { inTransaction } = require('../db');
const { toDoc } = require('../tables');
const {
  bad, notFound, str, num, bool, oneOf, strList, newId, HttpError,
} = require('../http');

const TAGS = ['Home', 'Office', 'On my way'];
const VEHICLE_TYPES = ['car', 'twoWheeler', 'threeWheeler', 'commercial'];

/** Guests save stations and vehicles before they have a profile. */
const ensureRow = (conn, uid) => conn.query(
  'INSERT IGNORE INTO users (uid, created_at, updated_at) VALUES (?, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6))',
  [uid],
);

const dropProfileReminder = (conn, uid) => conn.query(
  "DELETE FROM notifications WHERE user_uid = ? AND type = 'completeProfile'", [uid],
);

module.exports = (pool) => {
  const r = Router();

  const getUser = async (conn, uid) => {
    const [[row]] = await conn.query('SELECT * FROM users WHERE uid = ?', [uid]);
    return row ? toDoc('users', row) : null;
  };

  // ---------- profile ----------

  // null, not 404: the app shows "no profile yet".
  r.get('/', async (req, res) => res.json(await getUser(pool, req.uid)));

  // After every login: creates the profile the first time and fills in what
  // is still empty later. Never overwrites what the person typed.
  r.post('/sync', async (req, res) => {
    const name = str(req.body?.name, 'name', 255).trim();
    const email = str(req.body?.email, 'email', 320).trim();
    const photo = str(req.body?.photoUrl, 'photoUrl', 2000) || null;
    // Only Firebase can say that a number is verified.
    const verified = req.auth.phone_number || '';
    const phone = verified || str(req.body?.phone, 'phone', 20);

    res.json(await inTransaction(pool, async (conn) => {
      const [made] = await conn.query(
        `INSERT IGNORE INTO users
           (uid, phone, name, email, photo_url, phone_verified, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6))`,
        [req.uid, phone, name, email, photo, !!verified],
      );
      if (made.affectedRows) {
        if (!name || !email) {
          await conn.query(
            `INSERT INTO notifications (id, user_uid, type, title, body, created_at)
             VALUES (?, ?, 'completeProfile', ?, ?, UTC_TIMESTAMP(6))`,
            [newId(), req.uid, 'Hey! Let us know you better',
              'Complete your profile with your name and email. It takes less than a minute.'],
          );
        }
      } else {
        const [up] = await conn.query(
          `UPDATE users SET
             updated_at = IF((name = '' AND ? <> '') OR (email = '' AND ? <> '')
               OR (COALESCE(photo_url, '') = '' AND ? IS NOT NULL), UTC_TIMESTAMP(6), updated_at),
             name = IF(name = '', ?, name),
             email = IF(email = '', ?, email),
             photo_url = IF(COALESCE(photo_url, '') = '', COALESCE(?, photo_url), photo_url)
           WHERE uid = ?`,
          [name, email, photo, name, email, photo, req.uid],
        );
        if (up.changedRows) {
          const u = await getUser(conn, req.uid);
          if (u.name && u.email) await dropProfileReminder(conn, req.uid);
        }
      }
      return getUser(conn, req.uid);
    }));
  });

  r.patch('/', async (req, res) => {
    const name = str(req.body?.name, 'name', 255);
    const email = str(req.body?.email, 'email', 320);
    const setPhoto = req.body && 'photoUrl' in req.body;
    const photo = str(req.body?.photoUrl, 'photoUrl', 2000) || null;
    await inTransaction(pool, async (conn) => {
      const [u] = await conn.query(
        `UPDATE users SET name = ?, email = ?, ${setPhoto ? 'photo_url = ?,' : ''}
           updated_at = UTC_TIMESTAMP(6) WHERE uid = ?`,
        [name, email, ...(setPhoto ? [photo] : []), req.uid],
      );
      if (!u.affectedRows) throw notFound();
      if (name && email) await dropProfileReminder(conn, req.uid);
    });
    res.status(204).end();
  });

  r.put('/phone', async (req, res) => {
    const phone = str(req.body?.phone, 'phone', 20, { required: true });
    await ensureRow(pool, req.uid);
    await pool.query(
      'UPDATE users SET phone = ?, phone_verified = ?, updated_at = UTC_TIMESTAMP(6) WHERE uid = ?',
      [phone, req.auth.phone_number === phone, req.uid],
    );
    res.status(204).end();
  });

  r.put('/accepting', async (req, res) => {
    const on = bool(req.body?.accepting, 'accepting');
    await ensureRow(pool, req.uid);
    await pool.query('UPDATE users SET accepting = ? WHERE uid = ?', [on, req.uid]);
    res.status(204).end();
  });

  r.put('/terms', async (req, res) => {
    await ensureRow(pool, req.uid);
    await pool.query('UPDATE users SET terms_accepted_at = UTC_TIMESTAMP(6) WHERE uid = ?', [req.uid]);
    res.status(204).end();
  });

  // ---------- blocked people ----------

  r.get('/blocked', async (req, res) => {
    const [rows] = await pool.query('SELECT * FROM blocked_users WHERE user_uid = ?', [req.uid]);
    res.json(rows.map((x) => toDoc('blocked_users', x)));
  });
  r.put('/blocked/:uid', async (req, res) => {
    const other = str(req.params.uid, 'uid', 128, { required: true });
    if (other === req.uid) throw bad("You can't block yourself");
    await ensureRow(pool, req.uid);
    await pool.query(
      'INSERT IGNORE INTO blocked_users (user_uid, blocked_uid, blocked_at) VALUES (?, ?, UTC_TIMESTAMP(6))',
      [req.uid, other],
    );
    res.status(204).end();
  });
  r.delete('/blocked/:uid', async (req, res) => {
    await pool.query('DELETE FROM blocked_users WHERE user_uid = ? AND blocked_uid = ?', [req.uid, req.params.uid]);
    res.status(204).end();
  });

  // "Delete account". Chargers, vehicles, … go with the user row. Requests
  // stay as the other person's history (a host's earnings), but without
  // anything about this person. The safety copy goes too.
  r.delete('/', async (req, res) => {
    const uid = req.uid;
    await inTransaction(pool, async (conn) => {
      await conn.query(
        `UPDATE requests SET status = IF(status IN ('pending', 'accepted'), 'cancelled', status),
           driver_uid = '', driver_name = '', driver_phone = '', vehicle = '', note = ''
         WHERE driver_uid = ?`, [uid],
      );
      // A charger's name and place are often the host's own name and home.
      await conn.query(
        `UPDATE requests SET status = IF(status IN ('pending', 'accepted'), 'cancelled', status),
           host_uid = '', host_phone = NULL, charger_name = 'Deleted charger', lat = NULL, lng = NULL
         WHERE host_uid = ?`, [uid],
      );
      await conn.query('DELETE FROM reports WHERE uid = ?', [uid]);
      await conn.query('DELETE FROM charger_events WHERE uid = ?', [uid]);
      await conn.query('DELETE FROM blocked_users WHERE blocked_uid = ?', [uid]);
      await conn.query('DELETE FROM public_chargers WHERE host_uid = ?', [uid]);
      await conn.query('DELETE FROM users WHERE uid = ?', [uid]);
      await conn.query(
        `DELETE FROM firestore_archive WHERE path = ? OR LEFT(path, ?) = ? OR path = ?
           OR ? IN (data->>'$.uid', data->>'$.driverUid', data->>'$.hostUid')
           OR (path LIKE 'users/%/blocked/%' AND SUBSTRING_INDEX(path, '/', -1) = ?)`,
        [`users/${uid}`, uid.length + 7, `users/${uid}/`, `sessions/${uid}`, uid, uid],
      );
    });
    res.status(204).end();
  });

  // ---------- notifications ----------

  r.get('/notifications', async (req, res) => {
    const [rows] = await pool.query(
      'SELECT * FROM notifications WHERE user_uid = ? ORDER BY created_at DESC', [req.uid],
    );
    res.json(rows.map((x) => toDoc('notifications', x)));
  });
  r.delete('/notifications/:id', async (req, res) => {
    await pool.query('DELETE FROM notifications WHERE id = ? AND user_uid = ?', [req.params.id, req.uid]);
    res.status(204).end();
  });

  // ---------- vehicles (at most one is active) ----------

  r.get('/vehicles', async (req, res) => {
    const [rows] = await pool.query(
      'SELECT * FROM vehicles WHERE user_uid = ? ORDER BY added_at', [req.uid],
    );
    res.json(rows.map((x) => toDoc('vehicles', x)));
  });
  r.post('/vehicles', async (req, res) => {
    const b = req.body ?? {};
    const id = newId();
    const row = [
      oneOf(b.type, 'type', VEHICLE_TYPES),
      str(b.brand, 'brand', 40).trim(),
      str(b.model, 'model', 40).trim(),
      JSON.stringify(strList(b.plugs, 'plugs', 6)),
    ];
    await inTransaction(pool, async (conn) => {
      await ensureRow(conn, req.uid);
      await conn.query('UPDATE vehicles SET active = FALSE WHERE user_uid = ?', [req.uid]);
      await conn.query(
        `INSERT INTO vehicles (id, user_uid, type, brand, model, plugs, active, added_at)
         VALUES (?, ?, ?, ?, ?, ?, TRUE, UTC_TIMESTAMP(6))`,
        [id, req.uid, ...row],
      );
    });
    res.status(201).json({ id });
  });
  // id null = "Any vehicle".
  r.put('/vehicles/active', async (req, res) => {
    const id = req.body?.id ?? null;
    if (id !== null && typeof id !== 'string') throw bad('id must be text');
    await pool.query('UPDATE vehicles SET active = (id <=> ?) WHERE user_uid = ?', [id, req.uid]);
    res.status(204).end();
  });
  r.delete('/vehicles/:id', async (req, res) => {
    await pool.query('DELETE FROM vehicles WHERE id = ? AND user_uid = ?', [req.params.id, req.uid]);
    res.status(204).end();
  });

  // ---------- saved stations ----------

  const tagOf = (b) => (b?.tag == null ? null : oneOf(b.tag, 'tag', TAGS));

  r.get('/saved', async (req, res) => {
    const [rows] = await pool.query('SELECT * FROM saved_stations WHERE user_uid = ?', [req.uid]);
    res.json(rows.map((x) => toDoc('saved_stations', x)));
  });
  r.put('/saved/:stationId', async (req, res) => {
    const b = req.body ?? {};
    const id = str(req.params.stationId, 'stationId', 200, { required: true });
    const row = [
      str(b.name, 'name', 200), str(b.address, 'address', 300),
      num(b.lat, 'lat', -90, 90), num(b.lng, 'lng', -180, 180),
      tagOf(b), str(b.label, 'label', 40),
    ];
    await inTransaction(pool, async (conn) => {
      await ensureRow(conn, req.uid);
      await conn.query(
        `REPLACE INTO saved_stations
           (user_uid, station_id, name, address, lat, lng, tag, label, saved_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, UTC_TIMESTAMP(6))`,
        [req.uid, id, ...row],
      );
    });
    res.status(204).end();
  });
  r.patch('/saved/:stationId', async (req, res) => {
    const [u] = await pool.query(
      'UPDATE saved_stations SET tag = ?, label = ? WHERE user_uid = ? AND station_id = ?',
      [tagOf(req.body), str(req.body?.label, 'label', 40), req.uid, req.params.stationId],
    );
    if (!u.affectedRows) throw notFound();
    res.status(204).end();
  });
  r.delete('/saved/:stationId', async (req, res) => {
    await pool.query(
      'DELETE FROM saved_stations WHERE user_uid = ? AND station_id = ?', [req.uid, req.params.stationId],
    );
    res.status(204).end();
  });

  // ---------- charges logged by hand ----------

  r.get('/sessions', async (req, res) => {
    const [rows] = await pool.query(
      'SELECT * FROM charge_sessions WHERE user_uid = ? ORDER BY at DESC', [req.uid],
    );
    res.json(rows.map((x) => toDoc('charge_sessions', x)));
  });
  r.post('/sessions', async (req, res) => {
    const b = req.body ?? {};
    const id = newId();
    if (!(b.kwh > 0)) throw bad('kwh must be more than 0');
    const row = [
      num(b.kwh, 'kwh', 0, 300),
      num(b.cost, 'cost', 0, 50000, { int: true }),
      str(b.name, 'name', 80).trim(),
    ];
    await inTransaction(pool, async (conn) => {
      await ensureRow(conn, req.uid);
      await conn.query(
        'INSERT INTO charge_sessions (id, user_uid, kwh, cost, name, at) VALUES (?, ?, ?, ?, ?, UTC_TIMESTAMP(6))',
        [id, req.uid, ...row],
      );
    });
    res.status(201).json({ id });
  });
  r.delete('/sessions/:id', async (req, res) => {
    await pool.query('DELETE FROM charge_sessions WHERE id = ? AND user_uid = ?', [req.params.id, req.uid]);
    res.status(204).end();
  });

  // ---------- reports about a public station (one per person and station) ----------

  r.post('/reports', async (req, res) => {
    const b = req.body ?? {};
    const stationId = str(b.stationId, 'stationId', 200, { required: true });
    try {
      await pool.query(
        `INSERT INTO reports (id, station_id, station_name, source, lat, lng, reason, note, uid, status, created_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'open', UTC_TIMESTAMP(6))`,
        [
          `${req.uid}_${stationId}`, stationId, str(b.stationName, 'stationName', 200),
          str(b.source, 'source', 20),
          num(b.lat, 'lat', -90, 90, { nullable: true }), num(b.lng, 'lng', -180, 180, { nullable: true }),
          oneOf(b.reason, 'reason', ['not_working', 'wrong_location', 'wrong_details', 'closed', 'other']),
          str(b.note, 'note', 500), req.uid,
        ],
      );
    } catch (e) {
      if (e.code === 'ER_DUP_ENTRY') throw new HttpError(409, 'already_reported', 'Already reported');
      throw e;
    }
    res.status(201).end();
  });

  return r;
};
module.exports.ensureRow = ensureRow;
