-- ============================================================================
-- Migration 014: Admin-Managed India Expo Source Websites
-- ============================================================================
-- Lets administrators view all expo websites, add new websites, and toggle
-- Active / Deactive status directly from the ScanX Admin Panel.
-- Active websites are synced automatically to the user mobile/web app.
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.expo_sources (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  url TEXT NOT NULL UNIQUE,
  city TEXT NOT NULL DEFAULT '',
  state TEXT NOT NULL DEFAULT '',
  country TEXT NOT NULL DEFAULT 'India',
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  last_synced_at TIMESTAMPTZ,
  last_sync_status TEXT NOT NULL DEFAULT 'pending'
    CHECK (last_sync_status IN ('pending', 'synced', 'reachable', 'unreachable')),
  last_sync_message TEXT NOT NULL DEFAULT '',
  last_synced_count INT NOT NULL DEFAULT 0,
  created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.expos
  ADD COLUMN IF NOT EXISTS source_id UUID REFERENCES public.expo_sources(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_expo_sources_active
  ON public.expo_sources (is_active, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_expos_source_id
  ON public.expos (source_id);

DROP TRIGGER IF EXISTS update_expo_sources_updated_at ON public.expo_sources;
CREATE TRIGGER update_expo_sources_updated_at
  BEFORE UPDATE ON public.expo_sources
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

ALTER TABLE public.expo_sources ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "expo_sources_admin_all" ON public.expo_sources;
CREATE POLICY "expo_sources_admin_all"
  ON public.expo_sources FOR ALL
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

GRANT SELECT, INSERT, UPDATE, DELETE ON public.expo_sources TO authenticated, service_role;

-- Seed the verified official Indian expo websites currently used by ScanX
INSERT INTO public.expo_sources (
  name, url, city, state, country, is_active, last_sync_status, last_sync_message
) VALUES
(
  'India Expo Centre & Mart (IEML)',
  'https://indiaexpomart.com/events/',
  'Greater Noida', 'Uttar Pradesh', 'India', TRUE, 'synced',
  'Live JSON-LD event calendar feed'
),
(
  'HITEX Exhibition Center',
  'https://hitex.co.in/events/upcoming.html',
  'Hyderabad', 'Telangana', 'India', TRUE, 'synced',
  'Upcoming Hyderabad B2B exhibitions calendar'
),
(
  'CPHI & PMEC India',
  'https://www.cphi.com/india/en/home.html',
  'New Delhi', 'Delhi', 'India', TRUE, 'synced',
  'Official pharmaceutical expo metadata'
),
(
  'Engiexpo Industrial Exhibition',
  'https://engiexpo.com',
  'Ahmedabad', 'Gujarat', 'India', TRUE, 'reachable',
  'Official industrial machinery & engineering expo'
),
(
  'SITEX — Surat International Textile Expo',
  'https://sitex.sgcci.in',
  'Surat', 'Gujarat', 'India', TRUE, 'reachable',
  'Official SGCCI textile machinery exhibition'
),
(
  'IMTEX — Indian Machine Tool Exhibition',
  'https://www.imtex.in',
  'Bengaluru', 'Karnataka', 'India', TRUE, 'reachable',
  'Official IMTMA machine tool expo'
),
(
  'Plastivision India',
  'https://www.plastivision.org',
  'Mumbai', 'Maharashtra', 'India', TRUE, 'reachable',
  'Official AIPMA plastics exhibition'
),
(
  'ELECRAMA India',
  'https://elecrama.com',
  'Greater Noida', 'Uttar Pradesh', 'India', TRUE, 'reachable',
  'Official IEEMA electrical & power expo'
),
(
  'ITPO / AAHAR (Bharat Mandapam)',
  'https://indiatradefair.com',
  'New Delhi', 'Delhi', 'India', TRUE, 'reachable',
  'Official India Trade Promotion Organisation portal'
)
ON CONFLICT (url) DO NOTHING;

-- Backfill source_id on existing expos matching seeded websites
UPDATE public.expos e
SET source_id = s.id
FROM public.expo_sources s
WHERE e.source_id IS NULL
  AND (
    LOWER(e.source_url) LIKE '%' || LOWER(REGEXP_REPLACE(s.url, '^https?://(www\.)?([^/]+).*$', '\2')) || '%'
    OR LOWER(e.official_website) LIKE '%' || LOWER(REGEXP_REPLACE(s.url, '^https?://(www\.)?([^/]+).*$', '\2')) || '%'
  );
