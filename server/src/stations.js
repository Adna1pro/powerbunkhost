// The public stations file (stations.v1.json), kept in the stations table.

/** Field in the file -> column. */
const STATION_FIELDS = {
  id: 'id', lat: 'lat', lng: 'lng', name: 'name', address: 'address',
  connectors: 'connectors', ports: 'ports', kwMax: 'kw_max',
  operator: 'operator', src: 'src', unverified: 'unverified',
};

const q = (c) => `\`${c}\``;

/** The rows of the stations file, in its order. */
async function readStations(conn, fields) {
  const cols = fields.map((f) => STATION_FIELDS[f]);
  const [rows] = await conn.query({
    sql: `SELECT ${cols.map(q)} FROM stations ORDER BY position`, rowsAsArray: true,
  });
  return rows;
}

/** The whole file as text, in the format the app downloads. */
async function stationsFile(pool) {
  const [[cfg]] = await pool.query("SELECT data FROM app_config WHERE name = 'stations'");
  if (!cfg) return null;
  const { fields, ...meta } = cfg.data;
  const rows = await readStations(pool, fields);
  return JSON.stringify({ ...meta, count: rows.length, fields, rows });
}

module.exports = { STATION_FIELDS, readStations, stationsFile };
