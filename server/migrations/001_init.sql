-- Powerbunk app data, moved from Firestore. MySQL 8.0+.
--
-- * Ids are the Firestore document ids. They are case sensitive, so every
--   id column uses utf8mb4_bin.
-- * All times are UTC with microseconds, like Firestore.
-- * "details" and "draft" stay JSON: the app reads and writes each as one
--   piece, and their shape depends on the type of charger.

CREATE TABLE users (
  uid            VARCHAR(128) COLLATE utf8mb4_bin NOT NULL, -- Firebase Auth uid
  phone          VARCHAR(32)  NOT NULL DEFAULT '',          -- E.164
  name           VARCHAR(255) NOT NULL DEFAULT '',
  email          VARCHAR(320) NOT NULL DEFAULT '',
  photo_url      TEXT NULL,
  notify_me      BOOLEAN NOT NULL DEFAULT FALSE,
  phone_verified BOOLEAN NOT NULL DEFAULT FALSE,
  accepting      BOOLEAN NOT NULL DEFAULT TRUE,             -- host takes requests
  created_at     DATETIME(6) NULL,
  updated_at     DATETIME(6) NULL,
  PRIMARY KEY (uid),
  KEY idx_users_phone (phone),
  KEY idx_users_email (email)
);

CREATE TABLE chargers (
  id               VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
  user_uid         VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
  kind             VARCHAR(32)  NOT NULL DEFAULT 'evCharger', -- homeSocket, acCharger, portable, dcFast, evCharger
  property         VARCHAR(32)  NOT NULL DEFAULT 'individual', -- individual, commercial
  lat              DOUBLE NOT NULL DEFAULT 0,
  lng              DOUBLE NOT NULL DEFAULT 0,
  address_title    VARCHAR(500) NOT NULL DEFAULT '',
  address_subtitle VARCHAR(500) NOT NULL DEFAULT '',
  locality         VARCHAR(255) NOT NULL DEFAULT '',
  seq              INT NOT NULL DEFAULT 1,
  photo_urls       JSON NULL,
  custom_name      VARCHAR(255) NULL,
  status           VARCHAR(32) NOT NULL DEFAULT 'under_review', -- under_review, approved, needs_changes, rejected, suspended
  details_version  INT NOT NULL DEFAULT 0,                      -- 2 = all details were sent
  live             BOOLEAN NOT NULL DEFAULT FALSE,
  notified_stage   VARCHAR(32) NULL,
  review_note      TEXT NULL,
  rejection_reason TEXT NULL,
  reviewed_at      DATETIME(6) NULL,
  details          JSON NULL,
  draft            JSON NULL,                                   -- a change not sent yet
  created_at       DATETIME(6) NULL,
  PRIMARY KEY (id),
  KEY idx_chargers_user (user_uid, created_at),
  KEY idx_chargers_status (status),
  CONSTRAINT fk_chargers_user FOREIGN KEY (user_uid) REFERENCES users (uid) ON DELETE CASCADE
);

CREATE TABLE notifications (
  id         VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
  user_uid   VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
  type       VARCHAR(32)  NOT NULL DEFAULT 'info',
  title      VARCHAR(500) NOT NULL DEFAULT '',
  body       TEXT NOT NULL,
  charger_id VARCHAR(128) COLLATE utf8mb4_bin NULL,
  created_at DATETIME(6) NULL,
  PRIMARY KEY (id),
  KEY idx_notifications_user (user_uid, created_at),
  CONSTRAINT fk_notifications_user FOREIGN KEY (user_uid) REFERENCES users (uid) ON DELETE CASCADE
);

CREATE TABLE vehicles (
  id       VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
  user_uid VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
  type     VARCHAR(32)  NOT NULL DEFAULT 'car',
  brand    VARCHAR(100) NOT NULL DEFAULT '',
  model    VARCHAR(100) NOT NULL DEFAULT '',
  plugs    JSON NULL,
  active   BOOLEAN NOT NULL DEFAULT FALSE,
  added_at DATETIME(6) NULL,
  PRIMARY KEY (id),
  KEY idx_vehicles_user (user_uid, added_at),
  CONSTRAINT fk_vehicles_user FOREIGN KEY (user_uid) REFERENCES users (uid) ON DELETE CASCADE
);

CREATE TABLE saved_stations (
  user_uid   VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
  station_id VARCHAR(200) COLLATE utf8mb4_bin NOT NULL,
  name       VARCHAR(255) NOT NULL DEFAULT '',
  address    VARCHAR(500) NOT NULL DEFAULT '',
  lat        DOUBLE NULL,
  lng        DOUBLE NULL,
  tag        VARCHAR(32) NULL,
  label      VARCHAR(100) NOT NULL DEFAULT '',
  saved_at   DATETIME(6) NULL,
  PRIMARY KEY (user_uid, station_id),
  CONSTRAINT fk_saved_user FOREIGN KEY (user_uid) REFERENCES users (uid) ON DELETE CASCADE
);

-- Charges a driver logged by hand (Green impact).
CREATE TABLE charge_sessions (
  id       VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
  user_uid VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
  kwh      DOUBLE NULL,
  cost     INT NOT NULL DEFAULT 0,
  name     VARCHAR(255) NOT NULL DEFAULT '',
  at       DATETIME(6) NULL,
  PRIMARY KEY (id),
  KEY idx_sessions_user (user_uid, at),
  CONSTRAINT fk_sessions_user FOREIGN KEY (user_uid) REFERENCES users (uid) ON DELETE CASCADE
);

-- Driver -> host. No foreign keys: a request is history and stays when the
-- driver, the host or the charger is deleted (as in Firestore).
CREATE TABLE requests (
  id           VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
  status       VARCHAR(32)  NOT NULL DEFAULT 'pending', -- pending, accepted, declined, cancelled, done
  driver_uid   VARCHAR(128) COLLATE utf8mb4_bin NOT NULL DEFAULT '',
  driver_name  VARCHAR(255) NOT NULL DEFAULT '',
  driver_phone VARCHAR(32)  NOT NULL DEFAULT '',
  host_uid     VARCHAR(128) COLLATE utf8mb4_bin NOT NULL DEFAULT '',
  host_phone   VARCHAR(32)  NULL,
  charger_id   VARCHAR(128) COLLATE utf8mb4_bin NOT NULL DEFAULT '',
  charger_name VARCHAR(255) NOT NULL DEFAULT '',
  lat          DOUBLE NULL,
  lng          DOUBLE NULL,
  vehicle      VARCHAR(255) NOT NULL DEFAULT '',
  plugs        JSON NULL,
  eta_min      INT NOT NULL DEFAULT 0,
  note         VARCHAR(500) NOT NULL DEFAULT '',
  price        INT NULL,       -- rupees per kWh when sent
  amount       INT NULL,       -- rupees the host noted when done
  created_at   DATETIME(6) NULL,
  updated_at   DATETIME(6) NULL,
  PRIMARY KEY (id),
  KEY idx_requests_driver (driver_uid, created_at),
  KEY idx_requests_host (host_uid, created_at)
);

-- The part of an approved, live charger every driver may see.
CREATE TABLE public_chargers (
  id         VARCHAR(128) COLLATE utf8mb4_bin NOT NULL, -- = chargers.id
  host_uid   VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
  name       VARCHAR(255) NOT NULL DEFAULT '',
  address    VARCHAR(1000) NOT NULL DEFAULT '',
  lat        DOUBLE NULL,
  lng        DOUBLE NULL,
  kind       VARCHAR(32) NULL,
  plugs      JSON NULL,
  guns       INT NULL,
  price      INT NULL,
  accepting  BOOLEAN NOT NULL DEFAULT FALSE,
  busy       BOOLEAN NOT NULL DEFAULT FALSE,
  hours      JSON NULL,
  updated_at DATETIME(6) NULL,
  PRIMARY KEY (id),
  KEY idx_public_host (host_uid)
);

-- One view / directions / save per driver, charger and day.
CREATE TABLE charger_events (
  charger_id VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
  uid        VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
  day        CHAR(8)      NOT NULL, -- yyyymmdd
  kind       VARCHAR(16)  NOT NULL, -- view, directions, save
  at         DATETIME(6)  NULL,
  PRIMARY KEY (charger_id, kind, day, uid)
);

CREATE TABLE reports (
  id           VARCHAR(400) COLLATE utf8mb4_bin NOT NULL, -- <uid>_<station id>: one report each
  station_id   VARCHAR(200) COLLATE utf8mb4_bin NOT NULL DEFAULT '',
  station_name VARCHAR(255) NOT NULL DEFAULT '',
  source       VARCHAR(32)  NULL,
  lat          DOUBLE NULL,
  lng          DOUBLE NULL,
  reason       VARCHAR(32)  NOT NULL DEFAULT 'other',
  note         VARCHAR(1000) NOT NULL DEFAULT '',
  uid          VARCHAR(128) COLLATE utf8mb4_bin NOT NULL DEFAULT '',
  status       VARCHAR(32)  NOT NULL DEFAULT 'open', -- open, resolved, dismissed
  admin_note   TEXT NULL,
  reviewed_at  DATETIME(6) NULL,
  created_at   DATETIME(6) NULL,
  PRIMARY KEY (id),
  KEY idx_reports_status (status, created_at)
);

CREATE TABLE admins (
  uid        VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
  active     BOOLEAN NOT NULL DEFAULT FALSE,
  expires_at DATETIME(6) NULL,
  PRIMARY KEY (uid)
);

-- Website sign-ups (/api/register on powerbunk.in).
CREATE TABLE early_access (
  id           VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
  name         VARCHAR(255) NOT NULL DEFAULT '',
  mobile       VARCHAR(32)  NOT NULL DEFAULT '',
  country_code VARCHAR(8)   NULL,
  type         VARCHAR(32)  NULL,
  consent      BOOLEAN NOT NULL DEFAULT FALSE,
  created_at   DATETIME(6) NULL,
  PRIMARY KEY (id)
);

CREATE TABLE host_interests (
  id               VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
  name             VARCHAR(255) NOT NULL DEFAULT '',
  mobile           VARCHAR(32)  NOT NULL DEFAULT '',
  country_code     VARCHAR(8)   NULL,
  type             VARCHAR(32)  NULL,
  host_type        VARCHAR(32)  NULL, -- Individual, Commercial
  consent          BOOLEAN NOT NULL DEFAULT FALSE,
  status           VARCHAR(32)  NOT NULL DEFAULT 'pending', -- pending, approved, rejected
  rejection_reason TEXT NULL,
  reviewed_at      DATETIME(6) NULL,
  created_at       DATETIME(6) NULL,
  PRIMARY KEY (id)
);

-- EV list for the vehicle pickers.
CREATE TABLE ev_models (
  id           VARCHAR(200) COLLATE utf8mb4_bin NOT NULL,
  type         VARCHAR(32)  NOT NULL DEFAULT 'car',
  brand        VARCHAR(100) NOT NULL DEFAULT '',
  model        VARCHAR(200) NOT NULL DEFAULT '',
  plugs        JSON NULL,
  batteries    JSON NULL,
  range_km     INT NULL,
  top_kmh      INT NULL,
  year         INT NULL,
  price_from   INT NULL,
  ac_kw        DOUBLE NULL,
  dc_kw        DOUBLE NULL,
  discontinued BOOLEAN NOT NULL DEFAULT FALSE,
  body         VARCHAR(32) NULL,
  aliases      JSON NULL,
  sort_order   INT NULL,
  hidden       BOOLEAN NOT NULL DEFAULT FALSE,
  updated_at   DATETIME(6) NULL,
  PRIMARY KEY (id)
);

-- Public charging stations (the stations.v1.json file on Firebase Hosting).
CREATE TABLE stations (
  id         VARCHAR(200) COLLATE utf8mb4_bin NOT NULL,
  position   INT NOT NULL,             -- order in the file
  lat        DOUBLE NOT NULL,
  lng        DOUBLE NOT NULL,
  name       VARCHAR(500) NULL,
  address    VARCHAR(1000) NULL,
  connectors JSON NULL,
  ports      INT NULL,
  kw_max     DOUBLE NULL,
  operator   VARCHAR(255) NULL,
  src        VARCHAR(32) NULL,         -- ocm, osm, manual, pbin
  unverified TINYINT NULL,
  PRIMARY KEY (id),
  KEY idx_stations_lat_lng (lat, lng)
);

-- Small settings, e.g. ev_catalog { version } and stations { version, ... }.
-- Raising a version makes every phone download that list again.
CREATE TABLE app_config (
  name VARCHAR(100) COLLATE utf8mb4_bin NOT NULL,
  data JSON NOT NULL,
  PRIMARY KEY (name)
);

-- Every Firestore document exactly as it was, including collections and
-- fields the app no longer uses. Nothing reads this; it is the safety copy.
-- Contains personal data: deleting an account also deletes its rows here.
CREATE TABLE firestore_archive (
  path        VARCHAR(700) COLLATE utf8mb4_bin NOT NULL,
  data        JSON NOT NULL,
  create_time VARCHAR(40) NULL,
  update_time VARCHAR(40) NULL,
  PRIMARY KEY (path)
);

-- One row. Stops a second import from wiping what the app saved since.
CREATE TABLE import_state (
  id             TINYINT NOT NULL DEFAULT 1,
  imported_at    DATETIME(6) NULL,
  has_app_writes BOOLEAN NOT NULL DEFAULT FALSE,
  PRIMARY KEY (id)
);
INSERT INTO import_state (id) VALUES (1);
