-- 0079: make repository_entry_metadata.language nullable.
--
-- `language` was declared NOT NULL in 0071, but only the `publication` kind
-- collects a language. The `dataset` kind — and the new `statistics` kind, which
-- reuses the dataset-style metadata (format / temporal + spatial coverage /
-- rights holder / usage notes) — have no language field. The admin metadata
-- upsert inserts str("language"), which is NULL when the request carries no
-- language, so the NOT NULL constraint rejected every dataset/statistics metadata
-- save with a 500 ("failed to save entry metadata").
--
-- Language is optional metadata: relax the constraint. The upsert's ON CONFLICT
-- already preserves an existing language via COALESCE(excluded.language, …) and
-- the read path scans into *string, so no handler change is required.

ALTER TABLE repository_entry_metadata
  ALTER COLUMN language DROP NOT NULL;