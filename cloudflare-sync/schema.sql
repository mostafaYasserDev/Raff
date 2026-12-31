CREATE TABLE IF NOT EXISTS sync_blobs (
  account_id TEXT PRIMARY KEY,
  auth_hash TEXT NOT NULL,
  blob BLOB NOT NULL,
  size_bytes INTEGER NOT NULL,
  version INTEGER NOT NULL DEFAULT 1,
  updated_at TEXT NOT NULL,
  google_sub_hash TEXT
);

CREATE INDEX IF NOT EXISTS idx_sync_blobs_google ON sync_blobs(google_sub_hash);
