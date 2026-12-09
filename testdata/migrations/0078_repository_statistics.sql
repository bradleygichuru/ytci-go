-- 0078: add the `statistics` repository entry kind (additive).
--
-- Kinds are additive by design (see internal/handler/repository/types.go):
-- existing entries keep their kind and URLs. This migration widens the two
-- kind CHECK constraints to allow 'statistics' and seeds its category
-- taxonomy so canonicalCategory() resolves. Metadata is kind-agnostic in the
-- admin upsert — statistics reuses the dataset-style columns
-- (dataset_format, spatial_coverage, rights_holder, usage_notes) plus the
-- extra JSON — so no new metadata columns are required.

-- repository_entries.kind
ALTER TABLE repository_entries
  DROP CONSTRAINT IF EXISTS repository_entries_kind_check;
ALTER TABLE repository_entries
  ADD CONSTRAINT repository_entries_kind_check
    CHECK (kind IN (
      'competition_entry', 'innovation', 'conservation_resource', 'experience',
      'publication', 'dataset', 'youth_story', 'statistics'
    ));

-- repository_categories.kind
ALTER TABLE repository_categories
  DROP CONSTRAINT IF EXISTS repository_categories_kind_check;
ALTER TABLE repository_categories
  ADD CONSTRAINT repository_categories_kind_check
    CHECK (kind IN (
      'competition_entry', 'innovation', 'conservation_resource', 'experience',
      'publication', 'dataset', 'youth_story', 'statistics'
    ));

-- Statistics category taxonomy (idempotent via the (kind, slug) unique index).
INSERT INTO repository_categories (kind, name, slug, sort_order) VALUES
    ('statistics', 'Tourism statistics',      'tourism-statistics',      0),
    ('statistics', 'Conservation statistics', 'conservation-statistics', 1),
    ('statistics', 'Programme statistics',    'programme-statistics',    2),
    ('statistics', 'County statistics',       'county-statistics',       3),
    ('statistics', 'Youth statistics',        'youth-statistics',        4),
    ('statistics', 'Other',                   'other',                   5)
ON CONFLICT (kind, slug) DO NOTHING;