// How each Firestore collection maps to a MySQL table. Used by the API (row ->
// JSON the app understands), the import and the "nothing lost" check, so all
// three always agree.
//
// Each field: firestoreName: [column, type, default]
// default = what the app assumes when the field is missing (undefined = null).

const T = 'time', S = 'str', N = 'num', B = 'bool', J = 'json';

const TABLES = {
  users: {
    path: /^users\/([^/]+)$/,
    keys: ['uid'],
    fields: {
      phone: ['phone', S, ''],
      name: ['name', S, ''],
      email: ['email', S, ''],
      photoUrl: ['photo_url', S],
      notifyMe: ['notify_me', B, false],
      phoneVerified: ['phone_verified', B, false],
      accepting: ['accepting', B, true],
      termsAcceptedAt: ['terms_accepted_at', T],
      createdAt: ['created_at', T],
      updatedAt: ['updated_at', T],
    },
  },
  chargers: {
    path: /^users\/([^/]+)\/chargers\/([^/]+)$/,
    keys: ['user_uid', 'id'],
    fields: {
      kind: ['kind', S, 'evCharger'],
      property: ['property', S, 'individual'],
      lat: ['lat', N, 0],
      lng: ['lng', N, 0],
      addressTitle: ['address_title', S, ''],
      addressSubtitle: ['address_subtitle', S, ''],
      locality: ['locality', S, ''],
      seq: ['seq', N, 1],
      photoUrls: ['photo_urls', J],
      customName: ['custom_name', S],
      status: ['status', S, 'under_review'],
      detailsVersion: ['details_version', N, 0],
      live: ['live', B, false],
      notifiedStage: ['notified_stage', S],
      reviewNote: ['review_note', S],
      rejectionReason: ['rejection_reason', S],
      reviewedAt: ['reviewed_at', T],
      details: ['details', J],
      draft: ['draft', J],
      createdAt: ['created_at', T],
    },
  },
  notifications: {
    path: /^users\/([^/]+)\/notifications\/([^/]+)$/,
    keys: ['user_uid', 'id'],
    fields: {
      type: ['type', S, 'info'],
      title: ['title', S, ''],
      body: ['body', S, ''],
      chargerId: ['charger_id', S],
      createdAt: ['created_at', T],
    },
  },
  vehicles: {
    path: /^users\/([^/]+)\/vehicles\/([^/]+)$/,
    keys: ['user_uid', 'id'],
    fields: {
      type: ['type', S, 'car'],
      brand: ['brand', S, ''],
      model: ['model', S, ''],
      plugs: ['plugs', J],
      active: ['active', B, false],
      addedAt: ['added_at', T],
    },
  },
  saved_stations: {
    path: /^users\/([^/]+)\/saved\/([^/]+)$/,
    keys: ['user_uid', 'station_id'],
    fields: {
      stationId: ['station_id', S],
      name: ['name', S, ''],
      address: ['address', S, ''],
      lat: ['lat', N],
      lng: ['lng', N],
      tag: ['tag', S],
      label: ['label', S, ''],
      savedAt: ['saved_at', T],
    },
  },
  blocked_users: {
    path: /^users\/([^/]+)\/blocked\/([^/]+)$/,
    keys: ['user_uid', 'blocked_uid'],
    fields: { blockedAt: ['blocked_at', T] },
  },
  charge_sessions: {
    path: /^users\/([^/]+)\/sessions\/([^/]+)$/,
    keys: ['user_uid', 'id'],
    fields: {
      kwh: ['kwh', N],
      cost: ['cost', N, 0],
      name: ['name', S, ''],
      at: ['at', T],
    },
  },
  requests: {
    path: /^requests\/([^/]+)$/,
    keys: ['id'],
    fields: {
      status: ['status', S, 'pending'],
      driverUid: ['driver_uid', S, ''],
      driverName: ['driver_name', S, ''],
      driverPhone: ['driver_phone', S, ''],
      hostUid: ['host_uid', S, ''],
      hostPhone: ['host_phone', S],
      chargerId: ['charger_id', S, ''],
      chargerName: ['charger_name', S, ''],
      lat: ['lat', N],
      lng: ['lng', N],
      vehicle: ['vehicle', S, ''],
      plugs: ['plugs', J],
      etaMin: ['eta_min', N, 0],
      note: ['note', S, ''],
      price: ['price', N],
      amount: ['amount', N],
      createdAt: ['created_at', T],
      updatedAt: ['updated_at', T],
    },
  },
  public_chargers: {
    path: /^public_chargers\/([^/]+)$/,
    keys: ['id'],
    fields: {
      hostUid: ['host_uid', S, ''],
      name: ['name', S, ''],
      address: ['address', S, ''],
      lat: ['lat', N],
      lng: ['lng', N],
      kind: ['kind', S],
      plugs: ['plugs', J],
      guns: ['guns', N],
      price: ['price', N],
      accepting: ['accepting', B, false],
      busy: ['busy', B, false],
      hours: ['hours', J],
      updatedAt: ['updated_at', T],
    },
  },
  charger_events: {
    // The document id repeats uid, day and kind, so it is not stored.
    path: /^public_chargers\/([^/]+)\/events\/[^/]+$/,
    keys: ['charger_id'],
    fields: {
      uid: ['uid', S],
      day: ['day', S],
      kind: ['kind', S],
      at: ['at', T],
    },
    primary: ['charger_id', 'uid', 'day', 'kind'],
  },
  reports: {
    path: /^reports\/([^/]+)$/,
    keys: ['id'],
    fields: {
      stationId: ['station_id', S, ''],
      stationName: ['station_name', S, ''],
      source: ['source', S],
      lat: ['lat', N],
      lng: ['lng', N],
      reason: ['reason', S, 'other'],
      note: ['note', S, ''],
      uid: ['uid', S, ''],
      status: ['status', S, 'open'],
      adminNote: ['admin_note', S],
      reviewedAt: ['reviewed_at', T],
      createdAt: ['created_at', T],
    },
  },
  admins: {
    path: /^admins\/([^/]+)$/,
    keys: ['uid'],
    fields: { active: ['active', B, false], expiresAt: ['expires_at', T] },
  },
  early_access: {
    path: /^early_access\/([^/]+)$/,
    keys: ['id'],
    fields: {
      name: ['name', S, ''],
      mobile: ['mobile', S, ''],
      countryCode: ['country_code', S],
      type: ['type', S],
      consent: ['consent', B, false],
      createdAt: ['created_at', T],
    },
  },
  host_interests: {
    path: /^host_interests\/([^/]+)$/,
    keys: ['id'],
    fields: {
      name: ['name', S, ''],
      mobile: ['mobile', S, ''],
      countryCode: ['country_code', S],
      type: ['type', S],
      hostType: ['host_type', S],
      consent: ['consent', B, false],
      status: ['status', S, 'pending'],
      rejectionReason: ['rejection_reason', S],
      reviewedAt: ['reviewed_at', T],
      createdAt: ['created_at', T],
    },
  },
  ev_models: {
    path: /^ev_models\/([^/]+)$/,
    keys: ['id'],
    fields: {
      type: ['type', S, 'car'],
      brand: ['brand', S, ''],
      model: ['model', S, ''],
      plugs: ['plugs', J],
      batteries: ['batteries', J],
      rangeKm: ['range_km', N],
      topKmh: ['top_kmh', N],
      year: ['year', N],
      priceFrom: ['price_from', N],
      acKw: ['ac_kw', N],
      dcKw: ['dc_kw', N],
      discontinued: ['discontinued', B, false],
      body: ['body', S],
      aliases: ['aliases', J],
      order: ['sort_order', N],
      hidden: ['hidden', B, false],
      updatedAt: ['updated_at', T],
    },
  },
};

/** '2026-12-28T10:00:00.123456Z' -> '2026-12-28 10:00:00.123456' (UTC). */
const toSqlTime = (iso) => iso.replace('T', ' ').replace(/Z$/, '');
/** '2026-12-28 10:00:00.123456' -> '2026-12-28T10:00:00.123456Z'. */
const toIso = (sql) => `${sql.replace(' ', 'T')}Z`;

function toColumn(type, v, fallback) {
  if (v === undefined || v === null) return fallback ?? null;
  if (type === T) return toSqlTime(v);
  if (type === J) return JSON.stringify(v);
  return v;
}

function fromColumn(type, v) {
  if (v === null || v === undefined) return null;
  if (type === T) return toIso(v);
  if (type === B) return !!v;
  return v;
}

/** One MySQL row as the JSON object the app reads (Firestore field names). */
function toDoc(table, row) {
  const t = TABLES[table];
  const out = {};
  const id = row.id ?? row.station_id ?? row.blocked_uid ?? row.uid;
  if (id !== undefined) out.id = id;
  for (const [name, [col, type]] of Object.entries(t.fields)) {
    if (col in row) out[name] = fromColumn(type, row[col]);
  }
  return out;
}

module.exports = { TABLES, toDoc, toColumn, fromColumn, toSqlTime, toIso };
