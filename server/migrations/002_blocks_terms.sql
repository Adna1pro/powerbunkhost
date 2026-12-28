-- Play Store release: accepted terms and blocked people.
ALTER TABLE users ADD COLUMN terms_accepted_at DATETIME(6) NULL AFTER accepting;

-- user_uid does not want requests from, or to send them to, blocked_uid.
CREATE TABLE blocked_users (
  user_uid    VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
  blocked_uid VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,
  blocked_at  DATETIME(6) NULL,
  PRIMARY KEY (user_uid, blocked_uid),
  KEY idx_blocked_uid (blocked_uid),
  CONSTRAINT fk_blocked_user FOREIGN KEY (user_uid) REFERENCES users (uid) ON DELETE CASCADE
);
