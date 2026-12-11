-- ============================================================================
-- Migration 013: Enable Supabase Realtime for Live India Business Expos
-- ============================================================================
-- Allows the ScanX Flutter app to automatically receive newly discovered or
-- admin-published Indian expos in real time without restarting the app.
-- ============================================================================

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'expos'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.expos;
  END IF;
END $$;

-- Ensure upserts on (name, start_date, city) always work cleanly from sync-expos
CREATE UNIQUE INDEX IF NOT EXISTS uq_expos_name_start_city_idx
  ON public.expos (name, start_date, city);
