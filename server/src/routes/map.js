// Powerbunk chargers on every driver's map, and how often they are opened.
const { Router } = require('express');
const { toDoc } = require('../tables');
const {
  denied, notFound, str, num, bool, strList, map, oneOf, bad,
} = require('../http');

const KINDS = ['view', 'directions', 'save'];

module.exports = (pool) => {
  const r = Router();

  r.get('/public-chargers', async (req, res) => {
    const [rows] = await pool.query('SELECT * FROM public_chargers');
    res.json(rows.map((x) => toDoc('public_chargers', x)));
  });

  // The host's app publishes its live chargers. Where it is and what kind it
  // is come from the approved charger, not from the phone.
  r.put('/public-chargers/:id', async (req, res) => {
    const b = req.body ?? {};
    const row = [
      str(b.name, 'name', 200), str(b.address, 'address', 1000),
      JSON.stringify(strList(b.plugs, 'plugs', 8)),
      num(b.guns, 'guns', 0, 100, { nullable: true, int: true }),
      num(b.price, 'price', 0, 100000, { nullable: true, int: true }),
      bool(b.accepting, 'accepting'), bool(b.busy, 'busy'),
      b.hours == null ? null : JSON.stringify(map(b.hours, 'hours')),
    ];
    const [done] = await pool.query(
      `REPLACE INTO public_chargers
         (id, host_uid, lat, lng, kind, name, address, plugs, guns, price, accepting, busy, hours, updated_at)
       SELECT id, user_uid, lat, lng, kind, ?, ?, ?, ?, ?, ?, ?, ?, UTC_TIMESTAMP(6)
       FROM chargers WHERE id = ? AND user_uid = ? AND status = 'approved' AND live`,
      [...row, req.params.id, req.uid],
    );
    if (!done.affectedRows) throw denied('This charger is not live');
    res.status(204).end();
  });
  r.delete('/public-chargers/:id', async (req, res) => {
    await pool.query('DELETE FROM public_chargers WHERE id = ? AND host_uid = ?', [req.params.id, req.uid]);
    res.status(204).end();
  });

  // Counted once per driver, charger, day and kind.
  r.post('/public-chargers/:id/events', async (req, res) => {
    const kind = oneOf(req.body?.kind, 'kind', KINDS);
    const day = str(req.body?.day, 'day', 8);
    if (!/^\d{8}$/.test(day)) throw bad('day must be yyyymmdd');
    const [[p]] = await pool.query('SELECT host_uid FROM public_chargers WHERE id = ?', [req.params.id]);
    if (!p) throw notFound();
    if (p.host_uid === req.uid) throw denied('Your own charger is not counted');
    await pool.query(
      'INSERT IGNORE INTO charger_events (charger_id, uid, day, kind, at) VALUES (?, ?, ?, ?, UTC_TIMESTAMP(6))',
      [req.params.id, req.uid, day, kind],
    );
    res.status(204).end();
  });

  // Totals over the host's own chargers: { view, directions, save }.
  r.get('/me/engagement', async (req, res) => {
    const ids = str(req.query.ids, 'ids', 20000).split(',').filter(Boolean);
    const out = Object.fromEntries(KINDS.map((k) => [k, 0]));
    if (ids.length) {
      const [rows] = await pool.query(
        `SELECT e.kind, COUNT(*) AS n FROM charger_events e
         JOIN chargers c ON c.id = e.charger_id
         WHERE c.user_uid = ? AND c.id IN (?) GROUP BY e.kind`, [req.uid, ids],
      );
      for (const x of rows) if (x.kind in out) out[x.kind] = x.n;
    }
    res.json(out);
  });
  return r;
};
