-- Repository extensions for the institutional repository (wayfinder map #52,
-- ticket #64) — Go test-schema mirror of the ytci-tanstack Drizzle migration.
--
-- Additive only: nothing is renamed, dropped or made NOT NULL. Existing rows
-- and URLs are preserved. Applied to the Go integration-test database by
-- internal/db/testhelper.go, which runs every *.sql in lexical filename order.
--
-- Handlers that read/write the new columns land in tickets #65/#66/#67; this
-- file only keeps the Go test schema aligned with the admin Drizzle migration.

-- ---------------------------------------------------------------------------
-- Demo flag
-- ---------------------------------------------------------------------------

ALTER TABLE repository_entries
  ADD COLUMN IF NOT EXISTS is_demo boolean NOT NULL DEFAULT false;

ALTER TABLE repository_settings
  ADD COLUMN IF NOT EXISTS demo_records_visible boolean NOT NULL DEFAULT true;

CREATE INDEX IF NOT EXISTS repository_entries_is_demo_idx
  ON repository_entries (is_demo) WHERE is_demo;

-- ---------------------------------------------------------------------------
-- Type-specific metadata store (one row per entry, not EAV)
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS repository_entry_metadata (
    entry_id           uuid PRIMARY KEY REFERENCES repository_entries(id) ON DELETE CASCADE,
    doi                text,
    publisher          text,
    journal            text,
    issn               text,
    isbn               text,
    volume             text,
    issue              text,
    pages              text,
    publication_year   integer CHECK (publication_year BETWEEN 1900 AND 2100),
    peer_reviewed      boolean,
    license            text,
    language           text DEFAULT 'en',
    dataset_format     text,
    temporal_start     date,
    temporal_end       date,
    spatial_coverage   text,
    rights_holder      text,
    usage_notes        text,
    extra              jsonb NOT NULL DEFAULT '{}'::jsonb,
    search_terms       tsvector GENERATED ALWAYS AS (
                         to_tsvector('english',
                           coalesce(doi,'') || ' ' || coalesce(publisher,'') || ' ' ||
                           coalesce(journal,'') || ' ' || coalesce(usage_notes,''))
                       ) STORED,
    created_at         timestamp NOT NULL DEFAULT now(),
    updated_at         timestamp NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS repository_entry_metadata_search_idx
  ON repository_entry_metadata USING gin (search_terms);
CREATE INDEX IF NOT EXISTS repository_entry_metadata_publication_year_idx
  ON repository_entry_metadata (publication_year);
CREATE INDEX IF NOT EXISTS repository_entry_metadata_doi_idx
  ON repository_entry_metadata (doi) WHERE doi IS NOT NULL;

-- ---------------------------------------------------------------------------
-- County profile records (dedicated table, keyed by kenya_counties.gid)
-- ---------------------------------------------------------------------------

ALTER TABLE media_assets
  DROP CONSTRAINT IF EXISTS media_assets_entity_type_check;
ALTER TABLE media_assets
  ADD CONSTRAINT media_assets_entity_type_check
    CHECK (entity_type IN (
      'destination', 'story', 'event', 'course', 'conservation_activity',
      'user', 'audio_story', 'unlinked', 'repository_entry', 'county_profile'
    ));

CREATE TABLE IF NOT EXISTS county_profiles (
    county_gid         integer PRIMARY KEY REFERENCES kenya_counties(gid) ON DELETE CASCADE,
    slug               text NOT NULL,
    summary            text NOT NULL,
    body_md            text NOT NULL DEFAULT '',
    hero_media_id      uuid REFERENCES media_assets(id) ON DELETE SET NULL,
    highlights         text[] NOT NULL DEFAULT '{}'::text[],
    tourism_notes      text,
    conservation_notes text,
    featured           boolean NOT NULL DEFAULT false,
    is_demo            boolean NOT NULL DEFAULT false,
    status             text NOT NULL DEFAULT 'draft'
                       CHECK (status IN ('draft','published','archived')),
    published_at       timestamp,
    created_at         timestamp NOT NULL DEFAULT now(),
    updated_at         timestamp NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS county_profiles_slug_idx ON county_profiles (slug);
CREATE INDEX IF NOT EXISTS county_profiles_status_published_at_idx
  ON county_profiles (status, published_at DESC);

CREATE TABLE IF NOT EXISTS county_profile_media (
    id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    county_gid  integer NOT NULL REFERENCES county_profiles(county_gid) ON DELETE CASCADE,
    media_id    uuid NOT NULL REFERENCES media_assets(id) ON DELETE CASCADE,
    sort_order  integer NOT NULL DEFAULT 0
);

CREATE UNIQUE INDEX IF NOT EXISTS county_profile_media_county_media_idx
  ON county_profile_media (county_gid, media_id);
CREATE INDEX IF NOT EXISTS county_profile_media_county_sort_idx
  ON county_profile_media (county_gid, sort_order);

-- ---------------------------------------------------------------------------
-- County link on entries (backfilled by exact county name match)
-- ---------------------------------------------------------------------------

ALTER TABLE repository_entries
  ADD COLUMN IF NOT EXISTS county_gid integer REFERENCES kenya_counties(gid);

UPDATE repository_entries e
SET county_gid = kc.gid
FROM kenya_counties kc
WHERE e.county_gid IS NULL
  AND e.county IS NOT NULL
  AND lower(btrim(e.county)) = lower(kc.adm1_name);

CREATE INDEX IF NOT EXISTS repository_entries_county_gid_idx
  ON repository_entries (county_gid) WHERE county_gid IS NOT NULL;

-- ---------------------------------------------------------------------------
-- Widen kind check constraints (existing rows keep their kind)
-- ---------------------------------------------------------------------------

ALTER TABLE repository_entries
  DROP CONSTRAINT IF EXISTS repository_entries_kind_check;
ALTER TABLE repository_entries
  ADD CONSTRAINT repository_entries_kind_check
    CHECK (kind IN (
      'competition_entry', 'innovation', 'conservation_resource', 'experience',
      'publication', 'dataset', 'youth_story'
    ));

ALTER TABLE repository_categories
  DROP CONSTRAINT IF EXISTS repository_categories_kind_check;
ALTER TABLE repository_categories
  ADD CONSTRAINT repository_categories_kind_check
    CHECK (kind IN (
      'competition_entry', 'innovation', 'conservation_resource', 'experience',
      'publication', 'dataset', 'youth_story'
    ));

-- ---------------------------------------------------------------------------
-- New category taxonomy rows (idempotent)
-- ---------------------------------------------------------------------------

INSERT INTO repository_categories (kind, name, slug, sort_order) VALUES
    ('publication', 'Programme document', 'programme-document', 0),
    ('publication', 'Training manual', 'training-manual', 1),
    ('publication', 'Research report', 'research-report', 2),
    ('publication', 'Guideline', 'guideline', 3),
    ('publication', 'Annual report', 'annual-report', 4),
    ('publication', 'Policy brief', 'policy-brief', 5),
    ('publication', 'Other', 'other', 6),
    ('dataset', 'Programme dataset', 'programme-dataset', 0),
    ('dataset', 'County dataset', 'county-dataset', 1),
    ('dataset', 'Tourism dataset', 'tourism-dataset', 2),
    ('dataset', 'Conservation dataset', 'conservation-dataset', 3),
    ('dataset', 'Media catalogue', 'media-catalogue', 4),
    ('dataset', 'Other', 'other', 5),
    ('youth_story', 'Conservation', 'conservation', 0),
    ('youth_story', 'Tourism', 'tourism', 1),
    ('youth_story', 'Entrepreneurship', 'entrepreneurship', 2),
    ('youth_story', 'Women in tourism', 'women-in-tourism', 3),
    ('youth_story', 'Digital creators', 'digital-creators', 4),
    ('youth_story', 'Community impact', 'community-impact', 5),
    ('youth_story', 'Other', 'other', 6)
ON CONFLICT (kind, slug) DO NOTHING;
