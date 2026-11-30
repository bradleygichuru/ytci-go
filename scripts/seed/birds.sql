-- Bird species seed for internal testing. Idempotent by slug.
-- Seeds one Kenyan bird: the African Fish Eagle (Kenya's national bird).
BEGIN;

INSERT INTO content_languages (tag, english_name, native_name, coverage_tier, writing_direction, launch_phase, status)
VALUES ('en','English','English','full','ltr',1,'active'),
       ('sw','Swahili','Kiswahili','full','ltr',1,'active')
ON CONFLICT (tag) DO NOTHING;

INSERT INTO species (slug, scientific_name, authorship, taxonomic_rank, taxonomic_status, iucn_category, iucn_assessment_id, red_list_version, status_as_of, content_version, publication_state)
VALUES
 ('african-fish-eagle','Haliaeetus vocifer','(Linnaeus, 1766)','species','accepted','LC','IUCN-2016-african-fish-eagle','3.1','2016-10-01',1,'published')
ON CONFLICT (slug) DO UPDATE SET publication_state='published', updated_at=now();

-- Names (EN + SW)
INSERT INTO species_names (species_id, language_tag, script, name, name_type, review_status, preferred)
SELECT s.id, v.lang, v.script, v.name, 'common', 'reviewed', true
FROM species s
JOIN (VALUES
 ('african-fish-eagle','en','Latn','African Fish Eagle'),
 ('african-fish-eagle','sw','Latn','Kanga ya Mamba')
) AS v(slug, lang, script, name) ON v.slug = s.slug
WHERE NOT EXISTS (
  SELECT 1 FROM species_names n WHERE n.species_id = s.id AND n.language_tag = v.lang AND n.name = v.name
);

-- Content (EN + SW)
INSERT INTO species_content (species_id, language_tag, coverage_tier, summary, description, habitat, range_text, where_to_see_text, conservation_text, field_status, source_version, review_status, published_at)
SELECT s.id, v.lang, 'full', v.summary, v.description, v.habitat, v.range_text, v.where_text, v.conservation, '{}'::jsonb, 1, 'reviewed', now()
FROM species s
JOIN (VALUES
 ('african-fish-eagle','en',
  'The African Fish Eagle is a large, distinctive raptor with a white head, chestnut body and powerful yellow beak.',
  'A specialist fish-eater that hunts by swooping from a perch to snatch fish from the water surface. Its evocative call is one of the iconic sounds of Africa.',
  'Lakes, rivers, estuaries and coastal lagoons with abundant fish and tall perch trees.',
  'Widespread across sub-Saharan Africa near major water bodies; common around Lake Victoria, Lake Naivasha, Lake Baringo and the Kenyan coast.',
  'Lake Victoria, Lake Naivasha, Lake Baringo, Lake Nakuru, Kenyan coast.',
  'Least Concern. Widespread and locally abundant, though dependent on healthy fish populations and clean water.'),
 ('african-fish-eagle','sw',
  'Kanga ya Mamba ni ndege mkubwa wa kesi ambaye ana kichwa weupe, mwili wa rangi ya hawasi na pua nzito ya mananu.',
  'Kanga huwinda samaki kwa kupigania mstari na kupiga mdomoni chini ya maji kutoka kwenye mti wa kupigania. Sauti yake ni sauti ya asili ya Afrika.',
  'Mawimbi, mto, estuari na laguni za pwani yenye samaki nyingi na miti ya kujiandaa.',
  'Wameenea Afrika kusini mwa Sahara karibu na mawimbi makubwa; wanaonekana zanzu kwenye Victoria, Naivasha, Baringo na pwani ya Kenya.',
  'Victoria, Naivasha, Baringo, Nakuru, pwani ya Kenya.',
  'Hali ya kuwa hatarini hasa. Wameenea na wengi mahali paoni, lakini huangukia watu wa samaki matatu na maji saafi.')
) AS v(slug, lang, summary, description, habitat, range_text, where_text, conservation) ON v.slug = s.slug
WHERE NOT EXISTS (
  SELECT 1 FROM species_content c WHERE c.species_id = s.id AND c.language_tag = v.lang
);

-- Media (hero image)
INSERT INTO species_media (species_id, media_kind, storage_key, rights_holder, credit, licence_code, licence_url, sensitive_location, review_status, published_at)
SELECT s.id, 'image', 'species/birds/' || s.slug || '.jpg', 'Wikimedia Commons contributors', 'Wikimedia Commons', 'CC BY-SA 4.0', 'https://creativecommons.org/licenses/by-sa/4.0/', false, 'reviewed', now()
FROM species s
WHERE s.slug = 'african-fish-eagle'
  AND NOT EXISTS (SELECT 1 FROM species_media m WHERE m.species_id = s.id AND m.storage_key = 'species/birds/' || s.slug || '.jpg');

-- Where to see it
INSERT INTO species_where_to_see (species_id, protected_area, evidence_type, confidence, review_status, notes)
SELECT s.id, v.area, 'published_report', 'high', 'reviewed', v.notes
FROM species s
JOIN (VALUES
 ('african-fish-eagle','Lake Naivasha National Park','Resident pairs and high sighting rates around the lake.'),
 ('african-fish-eagle','Lake Baringo','Frequent perches on acacia trees along the shore.'),
 ('african-fish-eagle','Lake Victoria','Common along the Kenyan shoreline and islands.')
) AS v(slug, area, notes) ON v.slug = s.slug
WHERE NOT EXISTS (
  SELECT 1 FROM species_where_to_see w WHERE w.species_id = s.id AND w.protected_area = v.area
);

COMMIT;
