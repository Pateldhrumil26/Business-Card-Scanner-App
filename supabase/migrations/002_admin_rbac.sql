-- ============================================================================
-- Business Card Scanner App - Admin Panel & RBAC Migration
-- Run this SQL in your Supabase Dashboard -> SQL Editor AFTER 001_initial_schema.sql
-- ============================================================================

-- 0. ENSURE AUTHENTICATED & SERVICE_ROLE HAVE SCHEMA & TABLE PERMISSIONS (RLS STILL APPLIES TO AUTHENTICATED)
GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO authenticated;
GRANT ALL ON ALL TABLES IN SCHEMA public TO service_role;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO service_role;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO authenticated, service_role;

-- 1. ADD ROLE, ACCOUNT STATUS & ACTIVITY COLUMNS TO PROFILES
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS role TEXT NOT NULL DEFAULT 'user'
    CHECK (role IN ('user', 'admin')),
  ADD COLUMN IF NOT EXISTS is_active BOOLEAN NOT NULL DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS last_active_at TIMESTAMPTZ DEFAULT NOW();

CREATE INDEX IF NOT EXISTS idx_profiles_role ON public.profiles(role);
CREATE INDEX IF NOT EXISTS idx_profiles_is_active ON public.profiles(is_active);
CREATE INDEX IF NOT EXISTS idx_profiles_created_at ON public.profiles(created_at DESC);

-- Ensure signup trigger ALWAYS assigns role = 'user' (never allow self-registration as admin)
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id, name, email, mobile, role, is_active, last_active_at)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'name', ''),
    COALESCE(NEW.email, ''),
    COALESCE(NEW.raw_user_meta_data->>'mobile', ''),
    'user',
    TRUE,
    NOW()
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 2. HELPER FUNCTION: CHECK IF CURRENT USER IS AN ACTIVE ADMIN
-- SECURITY DEFINER avoids RLS recursion when querying public.profiles
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE id = auth.uid()
      AND role = 'admin'
      AND is_active = TRUE
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER STABLE;

-- 3. PREVENT PRIVILEGE ESCALATION ON PROFILES
-- Normal authenticated users cannot change their own `role` or `is_active`
CREATE OR REPLACE FUNCTION public.prevent_profile_privilege_escalation()
RETURNS TRIGGER AS $$
BEGIN
  IF (NEW.role IS DISTINCT FROM OLD.role OR NEW.is_active IS DISTINCT FROM OLD.is_active) THEN
    -- Allow SQL Editor (auth.uid() IS NULL / postgres), service_role Edge Functions, or an active Admin
    IF auth.uid() IS NOT NULL
       AND current_setting('role', true) NOT IN ('service_role', 'postgres', 'supabase_admin')
       AND NOT public.is_admin() THEN
      RAISE EXCEPTION 'Only administrators can modify role or account status.';
    END IF;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS trg_prevent_profile_privilege_escalation ON public.profiles;
CREATE TRIGGER trg_prevent_profile_privilege_escalation
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.prevent_profile_privilege_escalation();

-- 4. UPDATE ROW LEVEL SECURITY (RLS) POLICIES FOR ADMIN ACCESS

-- PROFILES: Admins can view & update all profiles; users can only view/update own
DROP POLICY IF EXISTS "Admins can view all profiles" ON public.profiles;
CREATE POLICY "Admins can view all profiles"
  ON public.profiles FOR SELECT
  USING (public.is_admin());

DROP POLICY IF EXISTS "Admins can update all profiles" ON public.profiles;
CREATE POLICY "Admins can update all profiles"
  ON public.profiles FOR UPDATE
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- BUSINESS CARDS: Admins can view all users' scanned business cards
DROP POLICY IF EXISTS "Admins can view all business cards" ON public.business_cards;
CREATE POLICY "Admins can view all business cards"
  ON public.business_cards FOR SELECT
  USING (public.is_admin());

-- CONTACTS: Admins can view all users' contacts
DROP POLICY IF EXISTS "Admins can view all contacts" ON public.contacts;
CREATE POLICY "Admins can view all contacts"
  ON public.contacts FOR SELECT
  USING (public.is_admin());

-- STORAGE: Allow Admins to read/manage card images in business-cards bucket
DROP POLICY IF EXISTS "Admins can access all card images" ON storage.objects;
CREATE POLICY "Admins can access all card images"
  ON storage.objects FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'business-cards'
    AND public.is_admin()
  );

-- 5. ADMIN DASHBOARD STATS RPC
CREATE OR REPLACE FUNCTION public.get_admin_dashboard_stats()
RETURNS JSON AS $$
DECLARE
  v_total_users INT;
  v_active_users INT;
  v_total_cards INT;
  v_total_contacts INT;
  v_recent_scans INT;
  v_recent_activity JSON;
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Forbidden: Admin access required';
  END IF;

  SELECT COUNT(*) INTO v_total_users FROM public.profiles;
  SELECT COUNT(*) INTO v_active_users FROM public.profiles WHERE is_active = TRUE;
  SELECT COUNT(*) INTO v_total_cards FROM public.business_cards;
  SELECT COUNT(*) INTO v_total_contacts FROM public.contacts;
  SELECT COUNT(*) INTO v_recent_scans
  FROM public.business_cards
  WHERE created_at >= NOW() - INTERVAL '7 days';

  SELECT COALESCE(json_agg(row_to_json(t)), '[]'::json) INTO v_recent_activity
  FROM (
    SELECT
      p.id,
      p.name,
      p.email,
      p.is_active AS "isActive",
      p.role,
      COUNT(bc.id)::INT AS "scannedCardsCount",
      MAX(bc.created_at) AS "latestScanDate"
    FROM public.profiles p
    LEFT JOIN public.business_cards bc ON bc.user_id = p.id
    GROUP BY p.id, p.name, p.email, p.is_active, p.role
    ORDER BY MAX(bc.created_at) DESC NULLS LAST, p.created_at DESC
    LIMIT 10
  ) t;

  RETURN json_build_object(
    'totalUsers', v_total_users,
    'activeUsers', v_active_users,
    'totalScannedCards', v_total_cards,
    'totalContacts', v_total_contacts,
    'recentScansCount', v_recent_scans,
    'recentActivity', v_recent_activity
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 6. ADMIN USER MANAGEMENT PAGINATED RPC (WITH SERVER-SIDE FILTERS)
CREATE OR REPLACE FUNCTION public.get_admin_users_summary(
  p_search TEXT DEFAULT '',
  p_status TEXT DEFAULT 'all', -- 'all', 'active', 'inactive'
  p_date_from TIMESTAMPTZ DEFAULT NULL,
  p_date_to TIMESTAMPTZ DEFAULT NULL,
  p_limit INT DEFAULT 20,
  p_offset INT DEFAULT 0
)
RETURNS JSON AS $$
DECLARE
  v_total INT;
  v_users JSON;
  v_search TEXT := LOWER(TRIM(COALESCE(p_search, '')));
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Forbidden: Admin access required';
  END IF;

  SELECT COUNT(*) INTO v_total
  FROM public.profiles p
  WHERE
    (v_search = '' OR LOWER(p.name) LIKE '%' || v_search || '%' OR LOWER(p.email) LIKE '%' || v_search || '%' OR LOWER(COALESCE(p.mobile, '')) LIKE '%' || v_search || '%')
    AND (p_status = 'all' OR (p_status = 'active' AND p.is_active = TRUE) OR (p_status = 'inactive' AND p.is_active = FALSE))
    AND (p_date_from IS NULL OR p.created_at >= p_date_from)
    AND (p_date_to IS NULL OR p.created_at <= p_date_to);

  SELECT COALESCE(json_agg(row_to_json(u)), '[]'::json) INTO v_users
  FROM (
    SELECT
      p.id,
      p.name,
      p.email,
      COALESCE(p.mobile, '') AS mobile,
      p.role,
      p.is_active AS "isActive",
      p.created_at AS "createdAt",
      p.last_active_at AS "lastActiveAt",
      (SELECT COUNT(*)::INT FROM public.business_cards bc WHERE bc.user_id = p.id) AS "totalCards",
      (SELECT COUNT(*)::INT FROM public.contacts c WHERE c.user_id = p.id) AS "totalContacts"
    FROM public.profiles p
    WHERE
      (v_search = '' OR LOWER(p.name) LIKE '%' || v_search || '%' OR LOWER(p.email) LIKE '%' || v_search || '%' OR LOWER(COALESCE(p.mobile, '')) LIKE '%' || v_search || '%')
      AND (p_status = 'all' OR (p_status = 'active' AND p.is_active = TRUE) OR (p_status = 'inactive' AND p.is_active = FALSE))
      AND (p_date_from IS NULL OR p.created_at >= p_date_from)
      AND (p_date_to IS NULL OR p.created_at <= p_date_to)
    ORDER BY p.created_at DESC
    LIMIT p_limit
    OFFSET p_offset
  ) u;

  RETURN json_build_object(
    'total', v_total,
    'users', v_users
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 7. ADMIN AUTO-CONFIRM CREATED USER EMAIL RPC
CREATE OR REPLACE FUNCTION public.admin_confirm_user_email(p_user_id UUID)
RETURNS VOID AS $$
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Forbidden: Admin access required';
  END IF;

  UPDATE auth.users
  SET email_confirmed_at = COALESCE(email_confirmed_at, NOW()),
      updated_at = NOW()
  WHERE id = p_user_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

GRANT EXECUTE ON FUNCTION public.admin_confirm_user_email(UUID) TO authenticated;

-- ============================================================================
-- TO CREATE YOUR FIRST ADMIN ACCOUNT:
-- 1. Register or create a user in Supabase Authentication -> Users.
-- 2. Run the following query in Supabase SQL Editor with that user's email:
--    UPDATE public.profiles SET role = 'admin', is_active = TRUE WHERE email = 'admin@yourcompany.com';
-- ============================================================================
