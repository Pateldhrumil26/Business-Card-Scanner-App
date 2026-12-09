-- ============================================================================
-- 011_contact_folders.sql
-- Add folder_name to public.contacts for organizing scanned cards by event/expo
-- ============================================================================

ALTER TABLE public.contacts
  ADD COLUMN IF NOT EXISTS folder_name TEXT NOT NULL DEFAULT '';

CREATE INDEX IF NOT EXISTS idx_contacts_user_folder
  ON public.contacts (user_id, folder_name);
