-- ============================================================================
-- Migration 017: Deduplicate Expos & Enforce Normalized Uniqueness
-- ============================================================================
-- Removes existing duplicate expo rows (keeping the best/oldest verified row)
-- and prevents future duplicates even if casing, dashes, or spaces differ.
-- ============================================================================

WITH ranked AS (
  SELECT
    id,
    ROW_NUMBER() OVER (
      PARTITION BY
        LOWER(TRIM(REGEXP_REPLACE(REGEXP_REPLACE(name, '[–—-]+', '-', 'g'), '\s+', ' ', 'g'))),
        start_date,
        LOWER(TRIM(REGEXP_REPLACE(city, '\s+', ' ', 'g')))
      ORDER BY
        is_published DESC,
        (verification_status = 'verified') DESC,
        (banner_url <> '') DESC,
        created_at ASC
    ) AS rn
  FROM public.expos
)
DELETE FROM public.expos
WHERE id IN (SELECT id FROM ranked WHERE rn > 1);

CREATE UNIQUE INDEX IF NOT EXISTS idx_expos_unique_normalized
  ON public.expos (
    LOWER(TRIM(REGEXP_REPLACE(REGEXP_REPLACE(name, '[–—-]+', '-', 'g'), '\s+', ' ', 'g'))),
    start_date,
    LOWER(TRIM(REGEXP_REPLACE(city, '\s+', ' ', 'g')))
  );
