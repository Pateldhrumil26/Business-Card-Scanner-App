-- ============================================================================
-- Business Card Scanner App - Supabase Initial Schema (Option B Serverless)
-- Run this SQL in your Supabase Dashboard -> SQL Editor
-- ============================================================================

-- Enable UUID extension if not already enabled
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================================================
-- 1. PROFILES TABLE (Extends auth.users)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  name TEXT NOT NULL DEFAULT '',
  email TEXT NOT NULL DEFAULT '',
  mobile TEXT DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view own profile"
  ON public.profiles FOR SELECT
  USING (auth.uid() = id);

CREATE POLICY "Users can update own profile"
  ON public.profiles FOR UPDATE
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);

CREATE POLICY "Users can insert own profile"
  ON public.profiles FOR INSERT
  WITH CHECK (auth.uid() = id);

-- Trigger to auto-create profile row when a new user signs up
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id, name, email, mobile)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'name', ''),
    COALESCE(NEW.email, ''),
    COALESCE(NEW.raw_user_meta_data->>'mobile', '')
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- ============================================================================
-- 2. BUSINESS CARDS TABLE
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.business_cards (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  original_image TEXT NOT NULL,
  back_image TEXT DEFAULT '',
  storage_path TEXT DEFAULT '',
  back_storage_path TEXT DEFAULT '',
  extracted_text TEXT DEFAULT '',
  processing_status TEXT NOT NULL DEFAULT 'completed'
    CHECK (processing_status IN ('pending', 'processing', 'completed', 'failed')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_business_cards_user_id ON public.business_cards(user_id);
CREATE INDEX IF NOT EXISTS idx_business_cards_created_at ON public.business_cards(user_id, created_at DESC);

ALTER TABLE public.business_cards ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view own business cards"
  ON public.business_cards FOR SELECT
  USING (auth.uid() = user_id);

CREATE POLICY "Users can insert own business cards"
  ON public.business_cards FOR INSERT
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update own business cards"
  ON public.business_cards FOR UPDATE
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can delete own business cards"
  ON public.business_cards FOR DELETE
  USING (auth.uid() = user_id);

-- ============================================================================
-- 3. CONTACTS TABLE
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.contacts (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  business_card_id UUID REFERENCES public.business_cards(id) ON DELETE SET NULL,
  card_image_url TEXT DEFAULT '',
  back_image_url TEXT DEFAULT '',
  person_name TEXT NOT NULL,
  company_name TEXT DEFAULT '',
  designation TEXT DEFAULT '',
  phone TEXT DEFAULT '',
  alternative_phone TEXT DEFAULT '',
  email TEXT DEFAULT '',
  website TEXT DEFAULT '',
  address TEXT DEFAULT '',
  city TEXT DEFAULT '',
  state TEXT DEFAULT '',
  country TEXT DEFAULT 'India',
  gst_number TEXT DEFAULT '',
  category TEXT DEFAULT 'Business',
  services_offered TEXT DEFAULT '',
  notes TEXT DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_contacts_user_created ON public.contacts(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_contacts_user_company ON public.contacts(user_id, company_name);
CREATE INDEX IF NOT EXISTS idx_contacts_user_person ON public.contacts(user_id, person_name);

ALTER TABLE public.contacts ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view own contacts"
  ON public.contacts FOR SELECT
  USING (auth.uid() = user_id);

CREATE POLICY "Users can insert own contacts"
  ON public.contacts FOR INSERT
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update own contacts"
  ON public.contacts FOR UPDATE
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can delete own contacts"
  ON public.contacts FOR DELETE
  USING (auth.uid() = user_id);

-- ============================================================================
-- 4. AUTO-UPDATE updated_at TRIGGER
-- ============================================================================
CREATE OR REPLACE FUNCTION public.update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS update_profiles_updated_at ON public.profiles;
CREATE TRIGGER update_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

DROP TRIGGER IF EXISTS update_business_cards_updated_at ON public.business_cards;
CREATE TRIGGER update_business_cards_updated_at
  BEFORE UPDATE ON public.business_cards
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

DROP TRIGGER IF EXISTS update_contacts_updated_at ON public.contacts;
CREATE TRIGGER update_contacts_updated_at
  BEFORE UPDATE ON public.contacts
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- ============================================================================
-- 5. DASHBOARD STATS RPC FUNCTION
-- ============================================================================
CREATE OR REPLACE FUNCTION public.get_dashboard_stats()
RETURNS JSON AS $$
DECLARE
  v_user_id UUID := auth.uid();
  v_total_cards INT;
  v_total_contacts INT;
  v_total_companies INT;
  v_recent_contacts INT;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;

  SELECT COUNT(*) INTO v_total_cards
  FROM public.business_cards
  WHERE user_id = v_user_id;

  SELECT COUNT(*) INTO v_total_contacts
  FROM public.contacts
  WHERE user_id = v_user_id;

  SELECT COUNT(DISTINCT company_name) INTO v_total_companies
  FROM public.contacts
  WHERE user_id = v_user_id
    AND company_name IS NOT NULL
    AND TRIM(company_name) <> '';

  SELECT COUNT(*) INTO v_recent_contacts
  FROM public.contacts
  WHERE user_id = v_user_id
    AND created_at >= NOW() - INTERVAL '7 days';

  RETURN json_build_object(
    'totalScannedCards', v_total_cards,
    'totalContacts', v_total_contacts,
    'totalCompanies', v_total_companies,
    'recentContactsCount', v_recent_contacts
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================================================
-- 6. STORAGE BUCKET FOR BUSINESS CARD IMAGES
-- ============================================================================
INSERT INTO storage.buckets (id, name, public)
VALUES ('business-cards', 'business-cards', true)
ON CONFLICT (id) DO NOTHING;

-- Allow authenticated users to upload into their own folder: <user_id>/<filename>
CREATE POLICY "Users can upload own card images"
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'business-cards'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

CREATE POLICY "Users can update own card images"
  ON storage.objects FOR UPDATE
  TO authenticated
  USING (
    bucket_id = 'business-cards'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

CREATE POLICY "Users can delete own card images"
  ON storage.objects FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'business-cards'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

CREATE POLICY "Public read access for card images"
  ON storage.objects FOR SELECT
  TO public
  USING (bucket_id = 'business-cards');
