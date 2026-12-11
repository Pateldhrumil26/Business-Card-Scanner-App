-- ============================================================================
-- 012_business_expos.sql
-- Live India Business Expo Finder: expos, saved_expos, storage bucket, RLS & Admin RPC
-- ============================================================================

-- 1. Public storage bucket for Expo Banners (managed exclusively by Admins)
INSERT INTO storage.buckets (id, name, public)
VALUES ('expo-banners', 'expo-banners', true)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "Public can view expo banners" ON storage.objects;
CREATE POLICY "Public can view expo banners"
  ON storage.objects FOR SELECT
  TO anon, authenticated
  USING (bucket_id = 'expo-banners');

DROP POLICY IF EXISTS "Admins can upload expo banners" ON storage.objects;
CREATE POLICY "Admins can upload expo banners"
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'expo-banners'
    AND public.is_admin()
  );

DROP POLICY IF EXISTS "Admins can update expo banners" ON storage.objects;
CREATE POLICY "Admins can update expo banners"
  ON storage.objects FOR UPDATE
  TO authenticated
  USING (bucket_id = 'expo-banners' AND public.is_admin())
  WITH CHECK (bucket_id = 'expo-banners' AND public.is_admin());

DROP POLICY IF EXISTS "Admins can delete expo banners" ON storage.objects;
CREATE POLICY "Admins can delete expo banners"
  ON storage.objects FOR DELETE
  TO authenticated
  USING (bucket_id = 'expo-banners' AND public.is_admin());

-- 2. Main Business Expos Table (India-defaulted)
CREATE TABLE IF NOT EXISTS public.expos (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  industry TEXT NOT NULL DEFAULT 'General Business',
  banner_url TEXT NOT NULL DEFAULT '',
  start_date DATE NOT NULL,
  end_date DATE NOT NULL CHECK (end_date >= start_date),
  timezone TEXT NOT NULL DEFAULT 'Asia/Kolkata',
  venue_name TEXT NOT NULL DEFAULT '',
  address TEXT NOT NULL DEFAULT '',
  city TEXT NOT NULL DEFAULT '',
  state TEXT NOT NULL DEFAULT '',
  country TEXT NOT NULL DEFAULT 'India',
  latitude DOUBLE PRECISION,
  longitude DOUBLE PRECISION,
  organiser_name TEXT NOT NULL DEFAULT '',
  organiser_website TEXT NOT NULL DEFAULT '',
  organiser_email TEXT NOT NULL DEFAULT '',
  organiser_phone TEXT NOT NULL DEFAULT '',
  visitor_registration_status TEXT NOT NULL DEFAULT 'unknown'
    CHECK (visitor_registration_status IN ('open', 'closed', 'soon', 'unknown')),
  visitor_registration_url TEXT NOT NULL DEFAULT '',
  exhibitor_registration_status TEXT NOT NULL DEFAULT 'unknown'
    CHECK (exhibitor_registration_status IN ('open', 'closed', 'soon', 'unknown')),
  exhibitor_registration_url TEXT NOT NULL DEFAULT '',
  entry_fee TEXT NOT NULL DEFAULT '',
  eligibility TEXT NOT NULL DEFAULT '',
  exhibitors_info TEXT NOT NULL DEFAULT '',
  official_website TEXT NOT NULL DEFAULT '',
  source_url TEXT NOT NULL DEFAULT '',
  verification_status TEXT NOT NULL DEFAULT 'unverified'
    CHECK (verification_status IN ('verified', 'pending', 'unverified')),
  is_published BOOLEAN NOT NULL DEFAULT TRUE,
  is_featured BOOLEAN NOT NULL DEFAULT FALSE,
  last_verified_at TIMESTAMPTZ,
  created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT uq_expos_name_start_city UNIQUE (name, start_date, city)
);

CREATE INDEX IF NOT EXISTS idx_expos_dates
  ON public.expos (start_date ASC, end_date ASC);

CREATE INDEX IF NOT EXISTS idx_expos_industry
  ON public.expos (industry);

CREATE INDEX IF NOT EXISTS idx_expos_location
  ON public.expos (country, state, city);

CREATE INDEX IF NOT EXISTS idx_expos_published_featured
  ON public.expos (is_published, is_featured);

DROP TRIGGER IF EXISTS update_expos_updated_at ON public.expos;
CREATE TRIGGER update_expos_updated_at
  BEFORE UPDATE ON public.expos
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

ALTER TABLE public.expos ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "expos_select_published_or_admin" ON public.expos;
CREATE POLICY "expos_select_published_or_admin"
  ON public.expos FOR SELECT
  TO authenticated
  USING (is_published = TRUE OR public.is_admin());

DROP POLICY IF EXISTS "expos_insert_admin" ON public.expos;
CREATE POLICY "expos_insert_admin"
  ON public.expos FOR INSERT
  TO authenticated
  WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "expos_update_admin" ON public.expos;
CREATE POLICY "expos_update_admin"
  ON public.expos FOR UPDATE
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "expos_delete_admin" ON public.expos;
CREATE POLICY "expos_delete_admin"
  ON public.expos FOR DELETE
  TO authenticated
  USING (public.is_admin());

GRANT SELECT, INSERT, UPDATE, DELETE ON public.expos TO authenticated, service_role;

-- 3. Saved Expos & Reminders Table
CREATE TABLE IF NOT EXISTS public.saved_expos (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  expo_id UUID NOT NULL REFERENCES public.expos(id) ON DELETE CASCADE,
  reminder_enabled BOOLEAN NOT NULL DEFAULT FALSE,
  attended BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT uq_saved_expos_user_expo UNIQUE (user_id, expo_id)
);

CREATE INDEX IF NOT EXISTS idx_saved_expos_user
  ON public.saved_expos (user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_saved_expos_expo
  ON public.saved_expos (expo_id);

ALTER TABLE public.saved_expos ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "saved_expos_select_own_or_admin" ON public.saved_expos;
CREATE POLICY "saved_expos_select_own_or_admin"
  ON public.saved_expos FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id OR public.is_admin());

DROP POLICY IF EXISTS "saved_expos_insert_own" ON public.saved_expos;
CREATE POLICY "saved_expos_insert_own"
  ON public.saved_expos FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "saved_expos_update_own" ON public.saved_expos;
CREATE POLICY "saved_expos_update_own"
  ON public.saved_expos FOR UPDATE
  TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "saved_expos_delete_own" ON public.saved_expos;
CREATE POLICY "saved_expos_delete_own"
  ON public.saved_expos FOR DELETE
  TO authenticated
  USING (auth.uid() = user_id);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.saved_expos TO authenticated, service_role;

-- 4. Admin Expo Statistics RPC
CREATE OR REPLACE FUNCTION public.get_admin_expo_stats()
RETURNS JSON AS $$
DECLARE
  v_total INT;
  v_published INT;
  v_verified INT;
  v_total_saves INT;
  v_total_reminders INT;
  v_counts JSON;
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Unauthorized: administrator role required.';
  END IF;

  SELECT COUNT(*) INTO v_total FROM public.expos WHERE LOWER(country) = 'india';
  SELECT COUNT(*) INTO v_published FROM public.expos WHERE is_published = TRUE AND LOWER(country) = 'india';
  SELECT COUNT(*) INTO v_verified FROM public.expos WHERE verification_status = 'verified' AND LOWER(country) = 'india';
  SELECT COUNT(*) INTO v_total_saves FROM public.saved_expos;
  SELECT COUNT(*) INTO v_total_reminders FROM public.saved_expos WHERE reminder_enabled = TRUE;

  SELECT COALESCE(json_object_agg(expo_id::text, cnt), '{}'::json)
  INTO v_counts
  FROM (
    SELECT expo_id, COUNT(*)::int AS cnt
    FROM public.saved_expos
    GROUP BY expo_id
  ) t;

  RETURN json_build_object(
    'total_expos', COALESCE(v_total, 0),
    'published_expos', COALESCE(v_published, 0),
    'verified_expos', COALESCE(v_verified, 0),
    'total_saves', COALESCE(v_total_saves, 0),
    'total_reminders', COALESCE(v_total_reminders, 0),
    'save_counts_by_expo', v_counts
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER STABLE;

GRANT EXECUTE ON FUNCTION public.get_admin_expo_stats() TO authenticated, service_role;

-- 5. Remove any non-India records (keeps database strictly India-only)
DELETE FROM public.expos WHERE LOWER(TRIM(country)) <> 'india';

-- 6. Initial Verified India Business Expos & Trade Fairs (Official Indian Organiser Sources)
-- Unverified optional fields (fees, exhibitor lists) intentionally left empty ('')
INSERT INTO public.expos (
  name, description, industry, start_date, end_date, timezone,
  venue_name, address, city, state, country, latitude, longitude,
  organiser_name, organiser_website,
  visitor_registration_status, visitor_registration_url,
  exhibitor_registration_status, exhibitor_registration_url,
  eligibility, official_website, source_url,
  verification_status, is_published, is_featured, last_verified_at
) VALUES
(
  'Engiexpo Industrial Engineering Exhibition – Ahmedabad',
  'B2B industrial machinery, automation, machine tools, welding, and manufacturing technology exhibition connecting Indian industrial buyers and OEM suppliers.',
  'Manufacturing & Engineering',
  '2026-12-19', '2026-12-21', 'Asia/Kolkata',
  'GMDC University Ground', '132 Feet Ring Road, Memnagar', 'Ahmedabad', 'Gujarat', 'India',
  23.0402, 72.5416,
  'Engiexpo Industrial Exhibitions', 'https://engiexpo.com',
  'open', 'https://engiexpo.com',
  'unknown', 'https://engiexpo.com',
  'Business visitors, engineers, procurement & manufacturing professionals',
  'https://engiexpo.com', 'https://engiexpo.com',
  'verified', TRUE, TRUE, NOW()
),
(
  'SITEX – Surat International Textile Expo',
  'Premier textile machinery, weaving, embroidery, digital textile printing, and technical textiles exhibition organised in India''s textile hub.',
  'Textiles & Apparel',
  '2027-02-20', '2027-02-22', 'Asia/Kolkata',
  'Surat International Exhibition and Convention Centre (SIECC)', 'Sarsana, Althan-Sarsana Road', 'Surat', 'Gujarat', 'India',
  21.1422, 72.7966,
  'Southern Gujarat Chamber of Commerce & Industry (SGCCI)', 'https://www.sgcci.in',
  'open', 'https://sitex.sgcci.in',
  'open', 'https://sitex.sgcci.in',
  'Textile manufacturers, garment exporters, traders & machinery buyers',
  'https://sitex.sgcci.in', 'https://www.sgcci.in',
  'verified', TRUE, TRUE, NOW()
),
(
  'IMTEX 2027 – Indian Metal-Cutting Machine Tool Exhibition',
  'Flagship Indian metal-cutting machine tools, manufacturing solutions, robotics, and digital factory exhibition.',
  'Manufacturing & Engineering',
  '2027-01-21', '2027-01-27', 'Asia/Kolkata',
  'Bangalore International Exhibition Centre (BIEC)', '10th Mile, Tumkur Road, Madavara', 'Bengaluru', 'Karnataka', 'India',
  13.0623, 77.4758,
  'Indian Machine Tool Manufacturers'' Association (IMTMA)', 'https://www.imtma.in',
  'open', 'https://www.imtex.in',
  'open', 'https://www.imtex.in',
  'Trade & business visitors',
  'https://www.imtex.in', 'https://www.imtex.in',
  'verified', TRUE, TRUE, NOW()
),
(
  'Plastivision India – International Plastics Exhibition',
  'Major Indian plastics processing machinery, raw materials, moulds, recycling, and polymer innovation trade show.',
  'Manufacturing & Engineering',
  '2027-01-21', '2027-01-25', 'Asia/Kolkata',
  'Bombay Exhibition Centre (NESCO)', 'Western Express Highway, Goregaon East', 'Mumbai', 'Maharashtra', 'India',
  19.1511, 72.8535,
  'All India Plastics Manufacturers'' Association (AIPMA)', 'https://www.aipma.net',
  'open', 'https://www.plastivision.org',
  'open', 'https://www.plastivision.org',
  'Plastics industry professionals, OEM buyers & manufacturers',
  'https://www.plastivision.org', 'https://www.plastivision.org',
  'verified', TRUE, TRUE, NOW()
),
(
  'ELECRAMA 2027 – Electrical & Power Ecosystem Expo',
  'India''s flagship showcase of electrical transmission, renewable energy, EV charging infrastructure, power electronics, and smart grid technologies.',
  'Energy & Electrical',
  '2027-02-20', '2027-02-24', 'Asia/Kolkata',
  'India Expo Mart (IEML)', 'Knowledge Park II, Greater Noida', 'Greater Noida', 'Uttar Pradesh', 'India',
  28.4614, 77.5005,
  'Indian Electrical & Electronics Manufacturers'' Association (IEEMA)', 'https://ieema.org',
  'open', 'https://elecrama.com',
  'open', 'https://elecrama.com',
  'Trade visitors, utility buyers, engineers & policy delegates',
  'https://elecrama.com', 'https://elecrama.com',
  'verified', TRUE, TRUE, NOW()
),
(
  'AAHAR – International Food & Hospitality Fair',
  'B2B food processing, F&B products, commercial kitchen equipment, packaging, and hospitality industry trade exhibition.',
  'Food & Hospitality',
  '2027-03-07', '2027-03-11', 'Asia/Kolkata',
  'Bharat Mandapam (Pragati Maidan)', 'Mathura Road, Pragati Maidan', 'New Delhi', 'Delhi', 'India',
  28.6186, 77.2435,
  'India Trade Promotion Organisation (ITPO)', 'https://indiatradefair.com',
  'soon', 'https://indiatradefair.com',
  'open', 'https://indiatradefair.com',
  'B2B trade & hospitality buyers',
  'https://indiatradefair.com', 'https://indiatradefair.com',
  'verified', TRUE, FALSE, NOW()
),
(
  'CPHI & PMEC India – Pharmaceutical Industry Expo',
  'India''s premier pharmaceutical ingredients, pharma machinery, cleanroom, lab technology, and contract manufacturing exhibition.',
  'Healthcare & Pharma',
  '2027-11-22', '2027-11-26', 'Asia/Kolkata',
  'India Expo Centre (IEML)', 'Knowledge Park II, Greater Noida', 'Greater Noida', 'Uttar Pradesh', 'India',
  28.4614, 77.5005,
  'Informa Markets India', 'https://www.cphi.com/india/en/home.html',
  'unknown', 'https://www.cphi.com/india/en/home.html',
  'open', 'https://www.cphi.com/india/en/home.html',
  'Pharma executives, R&D scientists & procurement heads',
  'https://www.cphi.com/india/en/home.html', 'https://www.cphi.com/india/en/home.html',
  'verified', TRUE, FALSE, NOW()
),
(
  'HIMTEX – Hyderabad International Machine Tool & Engineering Expo',
  'Industrial engineering, CNC machinery, metrology, robotics, and manufacturing automation exhibition in South India.',
  'Industrial Automation',
  '2026-08-20', '2026-08-24', 'Asia/Kolkata',
  'HITEX Exhibition Center', 'Izzatnagar, Madhapur', 'Hyderabad', 'Telangana', 'India',
  17.4706, 78.3773,
  'Hyderabad International Trade Expositions Ltd', 'https://www.himtex.in',
  'closed', 'https://www.himtex.in',
  'closed', 'https://www.himtex.in',
  'Manufacturing & engineering trade visitors',
  'https://www.himtex.in', 'https://www.himtex.in',
  'verified', TRUE, FALSE, NOW()
)
ON CONFLICT (name, start_date, city) DO NOTHING;

-- 7. Official banner photos scraped from each expo's official website
UPDATE public.expos e SET banner_url = b.url, updated_at = NOW()
FROM (VALUES
  ('engiexpo.com',       'https://engiexpo.com/Upload/Exhibition_BannerImage/2026/19_022107.jpg'),
  ('sitex.sgcci.in',     'https://sitex.sgcci.in/wp-content/uploads/2025/08/SIECC-main-banner.webp'),
  ('imtex.in',           'https://www.imtma.in/images/popup.webp'),
  ('plastivision.org',   'https://www.plastivision.org/assets/img/stats-bg-1.webp'),
  ('elecrama.com',       'https://elecrama.com/wp-content/uploads/2026/10/Web-Banner-with-Details-1920x580-2610.png'),
  ('indiatradefair.com', 'https://www.itpo.gov.in/assets/images/video-thumbnail.webp'),
  ('cphi.com',           'https://knect365.imgix.net/uploads/hero-india-image-2025-3bc368b00c3a435c72abeab768dc8197-3bc368b00c3a435c72abeab768dc8197.webp?auto=format&fit=max&w=1200'),
  ('himtex.in',          'https://himtex.in/assets/images/background/himtex-home.jpg')
) AS b(domain, url)
WHERE e.official_website ILIKE '%' || b.domain || '%'
  AND COALESCE(TRIM(e.banner_url), '') = '';
