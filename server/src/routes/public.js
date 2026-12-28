// Lists the app loads before sign-in: EV models and public stations.
const { Router } = require('express');
const { toDoc } = require('../tables');
const { stationsFile } = require('../stations');
const { notFound } = require('../http');

module.exports = (pool) => {
  const r = Router();

  const config = async (name) => {
    const [[row]] = await pool.query('SELECT data FROM app_config WHERE name = ?', [name]);
    return row?.data;
  };

  r.get('/ev-models/version', async (req, res) => {
    res.json({ version: (await config('ev_catalog'))?.version ?? 0 });
  });
  r.get('/ev-models', async (req, res) => {
    const [rows] = await pool.query('SELECT * FROM ev_models');
    res.json(rows.map((x) => toDoc('ev_models', x)));
  });

  // Lowest app version still allowed, for the "update required" screen.
  r.get('/app-version', async (req, res) => res.json((await config('app_version')) ?? {}));

  // Same two files as on Firebase Hosting. The big one is built once per
  // version and kept in memory.
  let file = { version: null, text: null };
  r.get('/stations/version.json', async (req, res) => {
    const c = await config('stations');
    if (!c) throw notFound();
    res.json({ version: c.version, file: 'stations.v1.json', count: c.count });
  });
  r.get('/stations/stations.v1.json', async (req, res) => {
    const c = await config('stations');
    if (!c) throw notFound();
    if (file.version !== c.version) file = { version: c.version, text: await stationsFile(pool) };
    res.set('Cache-Control', 'public, max-age=300').type('json').send(file.text);
  });
  return r;
};
