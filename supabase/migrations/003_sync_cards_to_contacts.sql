-- ============================================================================
-- 003_sync_cards_to_contacts.sql
-- Backfill any business_cards rows that do not yet have a linked contacts row
-- (for example, scans uploaded before clicking "Save Contact to CRM").
-- Run this once in Supabase Dashboard -> SQL Editor.
-- ============================================================================

INSERT INTO public.contacts (
  user_id,
  business_card_id,
  card_image_url,
  back_image_url,
  person_name,
  company_name,
  phone,
  email,
  notes,
  created_at
)
SELECT
  bc.user_id,
  bc.id AS business_card_id,
  COALESCE(bc.original_image, '') AS card_image_url,
  COALESCE(bc.back_image, '') AS back_image_url,
  COALESCE(
    NULLIF(
      TRIM(
        (
          SELECT line
          FROM unnest(regexp_split_to_array(COALESCE(bc.extracted_text, ''), E'\\r?\\n')) AS line
          WHERE TRIM(line) <> ''
            AND line !~ '@'
            AND line !~ '\d{6,}'
            AND LOWER(TRIM(line)) NOT LIKE 'www.%'
            AND LOWER(TRIM(line)) NOT LIKE 'http%'
          LIMIT 1
        )
      ),
      ''
    ),
    'Scanned Card'
  ) AS person_name,
  '' AS company_name,
  COALESCE(
    (regexp_match(COALESCE(bc.extracted_text, ''), '(\+?\d[\d\s\-]{8,14}\d)'))[1],
    ''
  ) AS phone,
  COALESCE(
    LOWER((regexp_match(COALESCE(bc.extracted_text, ''), '([a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,})'))[1]),
    ''
  ) AS email,
  'Synced from scanned business card' AS notes,
  bc.created_at
FROM public.business_cards bc
WHERE NOT EXISTS (
  SELECT 1
  FROM public.contacts c
  WHERE c.business_card_id = bc.id
);
