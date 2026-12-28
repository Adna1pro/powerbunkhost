// The team's review of chargers. The app needs it: without an approval no
// charger can go live. Only accounts in the admins table get in.
const { Router } = require('express');
const { inTransaction } = require('../db');
const { toDoc } = require('../tables');
const {
  denied, notFound, str, oneOf,
} = require('../http');

/** From status -> what the team may do. */
const MOVES = {
  under_review: ['approved', 'rejected', 'needs_changes'],
  approved: ['suspended'],
  suspended: ['approved', 'under_review'],
};

module.exports = (pool) => {
  const r = Router();
  r.use(async (req, res, next) => {
    const [[a]] = await pool.query(
      'SELECT uid FROM admins WHERE uid = ? AND active AND (expires_at IS NULL OR expires_at > UTC_TIMESTAMP(6))',
      [req.uid],
    );
    if (!a) throw denied('Only for the Powerbunk team');
    next();
  });

  r.get('/chargers', async (req, res) => {
    const status = oneOf(req.query.status || 'under_review', 'status',
      ['under_review', 'approved', 'needs_changes', 'rejected', 'suspended']);
    const [rows] = await pool.query(
      `SELECT c.*, u.name AS host_name, u.phone AS host_phone FROM chargers c
       JOIN users u ON u.uid = c.user_uid WHERE c.status = ? ORDER BY c.created_at LIMIT 500`, [status],
    );
    res.json(rows.map((x) => ({
      ...toDoc('chargers', x), hostUid: x.user_uid, hostName: x.host_name, hostPhone: x.host_phone,
    })));
  });

  // { status, note }. A note is required for everything except approving a
  // charger under review; the host sees it.
  r.post('/chargers/:id/review', async (req, res) => {
    const to = str(req.body?.status, 'status', 32, { required: true });
    await inTransaction(pool, async (conn) => {
      const [[c]] = await conn.query('SELECT * FROM chargers WHERE id = ? FOR UPDATE', [req.params.id]);
      if (!c) throw notFound();
      if (!MOVES[c.status]?.includes(to)) throw denied(`A charger that is ${c.status} can't become ${to}`);
      const first = c.status === 'under_review' && to === 'approved';
      const note = first ? null : str(req.body?.note, 'note', 500, { required: true });
      await conn.query(
        `UPDATE chargers SET status = ?, reviewed_at = UTC_TIMESTAMP(6),
           review_note = ?, rejection_reason = ? WHERE id = ?`,
        [to, to === 'rejected' ? null : note, to === 'rejected' ? note : null, c.id],
      );
      if (to !== 'approved') await conn.query('DELETE FROM public_chargers WHERE id = ?', [c.id]);
    });
    res.status(204).end();
  });
  return r;
};
