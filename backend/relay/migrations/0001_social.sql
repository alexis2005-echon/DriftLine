-- DriftLine Online Social, Identity, Avatars & Messaging schema (Cloudflare D1)
CREATE TABLE IF NOT EXISTS players (
  id              TEXT PRIMARY KEY,
  display_name    TEXT NOT NULL DEFAULT 'Driver',
  tag             TEXT NOT NULL,
  name_lower      TEXT NOT NULL,
  avatar_type     TEXT NOT NULL DEFAULT 'preset',
  avatar_val      TEXT NOT NULL DEFAULT 'helmet_green',
  avatar_blob     BLOB,
  avatar_rev      INTEGER NOT NULL DEFAULT 0,
  avatar_banned   INTEGER NOT NULL DEFAULT 0,
  dm_privacy      TEXT NOT NULL DEFAULT 'everyone',
  fcm_token       TEXT NOT NULL DEFAULT '',
  name_changed_at INTEGER NOT NULL DEFAULT 0,
  created_at      INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS direct_messages (
  id           INTEGER PRIMARY KEY AUTOINCREMENT,
  thread_id    TEXT NOT NULL,
  sender_id    TEXT NOT NULL,
  recipient_id TEXT NOT NULL,
  body         TEXT NOT NULL,
  created_at   INTEGER NOT NULL,
  read_at      INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS idx_dm_thread ON direct_messages(thread_id, id DESC);
CREATE INDEX IF NOT EXISTS idx_dm_unread ON direct_messages(recipient_id, read_at);

CREATE TABLE IF NOT EXISTS blocks (
  blocker_id TEXT NOT NULL,
  blocked_id TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  PRIMARY KEY (blocker_id, blocked_id)
);

CREATE TABLE IF NOT EXISTS reports (
  id          INTEGER PRIMARY KEY AUTOINCREMENT,
  reporter_id TEXT NOT NULL,
  target_id   TEXT NOT NULL,
  kind        TEXT NOT NULL,
  sample      TEXT NOT NULL,
  created_at  INTEGER NOT NULL
);
