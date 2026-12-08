-- ============================================================================
-- 008_qr_scans.sql
-- Universal QR & Barcode scan history with strict user-owned RLS
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.qr_scans (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  category TEXT NOT NULL CHECK (
    category IN ('contact', 'event_badge', 'payment_upi', 'wifi', 'url', 'product', 'text')
  ),
  title TEXT NOT NULL,
  subtitle TEXT,
  raw_value TEXT NOT NULL,
  barcode_format TEXT,
  parsed_data JSONB NOT NULL DEFAULT '{}'::jsonb,
  linked_contact_id UUID REFERENCES public.contacts(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_qr_scans_user_created
  ON public.qr_scans (user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_qr_scans_user_raw_value
  ON public.qr_scans (user_id, raw_value);

-- Ensure linked_contact_id belongs to the same user_id
CREATE OR REPLACE FUNCTION public.validate_qr_scan_contact_owner()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  IF NEW.linked_contact_id IS NOT NULL THEN
    IF NOT EXISTS (
      SELECT 1 FROM public.contacts c
      WHERE c.id = NEW.linked_contact_id AND c.user_id = NEW.user_id
    ) THEN
      RAISE EXCEPTION 'linked_contact_id does not belong to the scan owner';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_qr_scan_contact_owner ON public.qr_scans;
CREATE TRIGGER trg_validate_qr_scan_contact_owner
  BEFORE INSERT OR UPDATE ON public.qr_scans
  FOR EACH ROW
  EXECUTE FUNCTION public.validate_qr_scan_contact_owner();

ALTER TABLE public.qr_scans ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "qr_scans_select_own_or_admin" ON public.qr_scans;
CREATE POLICY "qr_scans_select_own_or_admin"
  ON public.qr_scans FOR SELECT
  USING (auth.uid() = user_id OR public.is_admin());

DROP POLICY IF EXISTS "qr_scans_insert_own" ON public.qr_scans;
CREATE POLICY "qr_scans_insert_own"
  ON public.qr_scans FOR INSERT
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "qr_scans_update_own" ON public.qr_scans;
CREATE POLICY "qr_scans_update_own"
  ON public.qr_scans FOR UPDATE
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "qr_scans_delete_own" ON public.qr_scans;
CREATE POLICY "qr_scans_delete_own"
  ON public.qr_scans FOR DELETE
  USING (auth.uid() = user_id);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.qr_scans TO authenticated, service_role;
