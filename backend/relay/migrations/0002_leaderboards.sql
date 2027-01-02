-- DriftLine Online Leaderboards schema (Cloudflare D1)
CREATE TABLE IF NOT EXISTS online_stats (
  player_id  TEXT PRIMARY KEY,
  wins       INTEGER NOT NULL DEFAULT 0,
  podiums    INTEGER NOT NULL DEFAULT 0,
  races      INTEGER NOT NULL DEFAULT 0,
  rating     INTEGER NOT NULL DEFAULT 1000,
  updated_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_stats_rank ON online_stats(wins DESC, rating DESC);

CREATE TABLE IF NOT EXISTS track_records (
  route       TEXT NOT NULL,
  tier        TEXT NOT NULL,
  mode        TEXT NOT NULL,
  laps        INTEGER NOT NULL,
  own_parts   INTEGER NOT NULL DEFAULT 0,
  player_id   TEXT NOT NULL,
  car_id      INTEGER NOT NULL,
  best_ms     INTEGER NOT NULL,
  achieved_at INTEGER NOT NULL,
  PRIMARY KEY (route, tier, mode, laps, own_parts, player_id)
);
CREATE INDEX IF NOT EXISTS idx_track_best
  ON track_records(route, tier, mode, laps, own_parts, best_ms ASC);
