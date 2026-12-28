// Charging requests. A driver sends and cancels; the host accepts, declines
// or marks done.
const { Router } = require('express');
const { inTransaction } = require('../db');
const { toDoc } = require('../tables');
const {
  denied, notFound, str, num, strList, oneOf, newId,
} = require('../http');

module.exports = (pool) => {
  const r = Router();
  const list = (column) => async (req, res) => {
    const [rows] = await pool.query(
      `SELECT * FROM requests WHERE ${column} = ? ORDER BY created_at DESC`, [req.uid],
    );
    res.json(rows.map((x) => toDoc('requests', x)));
  };
  r.get('/mine', list('driver_uid'));
  r.get('/hosting', list('host_uid'));

  r.get('/:id', async (req, res) => {
    const [[x]] = await pool.query(
      'SELECT * FROM requests WHERE id = ? AND (driver_uid = ? OR host_uid = ?)',
      [req.params.id, req.uid, req.uid],
    );
    res.json(x ? toDoc('requests', x) : null);
  });

  r.post('/', async (req, res) => {
    const b = req.body ?? {};
    const id = newId();
    const chargerId = str(b.chargerId, 'chargerId', 128, { required: true });
    const fields = [
      str(b.driverName, 'driverName', 100).trim(), str(b.driverPhone, 'driverPhone', 20),
      str(b.vehicle, 'vehicle', 100), JSON.stringify(strList(b.plugs, 'plugs', 10)),
      num(b.etaMin ?? 0, 'etaMin', 0, 240, { int: true }), str(b.note, 'note', 300).trim(),
    ];
    // Host, place and price come from the live charger, not from the phone.
    const [done] = await pool.query(
      `INSERT INTO requests (id, driver_uid, driver_name, driver_phone, vehicle, plugs, eta_min, note,
         host_uid, charger_id, charger_name, lat, lng, price, created_at, updated_at)
       SELECT ?, ?, ?, ?, ?, ?, ?, ?, host_uid, id, name, lat, lng, price, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6)
       FROM public_chargers p WHERE id = ? AND host_uid <> ? AND NOT EXISTS (
         SELECT 1 FROM blocked_users b WHERE (b.user_uid = p.host_uid AND b.blocked_uid = ?)
           OR (b.user_uid = ? AND b.blocked_uid = p.host_uid))`,
      [id, req.uid, ...fields, chargerId, req.uid, req.uid, req.uid],
    );
    if (!done.affectedRows) throw denied('This charger does not take requests now');
    res.status(201).json({ id });
  });

  r.post('/:id/status', async (req, res) => {
    const b = req.body ?? {};
    const to = oneOf(b.status, 'status', ['accepted', 'declined', 'done', 'cancelled']);
    await inTransaction(pool, async (conn) => {
      const [[x]] = await conn.query('SELECT * FROM requests WHERE id = ? FOR UPDATE', [req.params.id]);
      if (!x || (x.driver_uid !== req.uid && x.host_uid !== req.uid)) throw notFound();
      const ok = to === 'cancelled'
        ? x.driver_uid === req.uid && ['pending', 'accepted'].includes(x.status)
        : x.host_uid === req.uid && {
          accepted: ['pending'],
          declined: ['pending', 'accepted'], // accepted: the host blocked the driver
          done: ['accepted'],
        }[to].includes(x.status);
      if (!ok) throw denied(`A ${x.status} request can't become ${to}`);
      const phone = to === 'accepted' ? str(b.hostPhone, 'hostPhone', 20) : x.host_phone;
      const amount = to === 'done'
        ? num(b.amount, 'amount', 0, 100000, { nullable: true, int: true }) : x.amount;
      await conn.query(
        'UPDATE requests SET status = ?, host_phone = ?, amount = ?, updated_at = UTC_TIMESTAMP(6) WHERE id = ?',
        [to, phone, amount, x.id],
      );
    });
    res.status(204).end();
  });
  return r;
};
