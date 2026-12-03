-- ============================================================================
-- 004_extraction_metadata.sql
-- Adds optional extraction metadata columns to public.business_cards
-- while preserving all existing tables, RLS policies, and Admin Panel queries.
-- ============================================================================

ALTER TABLE public.business_cards
  ADD COLUMN IF NOT EXISTS extraction_method TEXT DEFAULT 'local_parser',
  ADD COLUMN IF NOT EXISTS extraction_model TEXT DEFAULT '',
  ADD COLUMN IF NOT EXISTS extraction_confidence NUMERIC(4,3) DEFAULT NULL;
