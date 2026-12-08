-- ============================================================================
-- 009_qr_share_links.sql
-- Shareable QR links (public & atomic one-time) with hashed tokens and RLS
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.qr_share_links (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  category TEXT NOT NULL CHECK (
    category IN ('contact', 'event_badge', 'payment_upi', 'wifi', 'url', 'product', 'text')
  ),
  title TEXT NOT NULL,
  shared_data JSONB NOT NULL DEFAULT '{}'::jsonb,
  token_hash TEXT NOT NULL UNIQUE,
  link_type TEXT NOT NULL DEFAULT 'public' CHECK (link_type IN ('public', 'one_time')),
  expires_at TIMESTAMPTZ,
  used_at TIMESTAMPTZ,
  revoked_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_qr_share_links_user_created
  ON public.qr_share_links (user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_qr_share_links_token_hash
  ON public.qr_share_links (token_hash);

ALTER TABLE public.qr_share_links ENABLE ROW LEVEL SECURITY;

-- Only owners (and admins) can view/manage their share links directly.
-- Public visitors must access via validated Edge Functions.
DROP POLICY IF EXISTS "qr_share_links_select_own" ON public.qr_share_links;
CREATE POLICY "qr_share_links_select_own"
  ON public.qr_share_links FOR SELECT
  USING (auth.uid() = user_id OR public.is_admin());

DROP POLICY IF EXISTS "qr_share_links_insert_own" ON public.qr_share_links;
CREATE POLICY "qr_share_links_insert_own"
  ON public.qr_share_links FOR INSERT
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "qr_share_links_update_own" ON public.qr_share_links;
CREATE POLICY "qr_share_links_update_own"
  ON public.qr_share_links FOR UPDATE
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "qr_share_links_delete_own" ON public.qr_share_links;
CREATE POLICY "qr_share_links_delete_own"
  ON public.qr_share_links FOR DELETE
  USING (auth.uid() = user_id);

-- Atomic one-time token consumption: prevents race conditions when two visitors
-- click "View Details" simultaneously.
CREATE OR REPLACE FUNCTION public.consume_qr_share_token(p_token_hash TEXT)
RETURNS TABLE (
  id UUID,
  category TEXT,
  title TEXT,
  shared_data JSONB,
  link_type TEXT,
  expires_at TIMESTAMPTZ,
  used_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  RETURN QUERY
  UPDATE public.qr_share_links q
  SET used_at = now()
  WHERE q.token_hash = p_token_hash
    AND q.link_type = 'one_time'
    AND q.revoked_at IS NULL
    AND q.used_at IS NULL
    AND (q.expires_at IS NULL OR q.expires_at > now())
  RETURNING
    q.id,
    q.category,
    q.title,
    q.shared_data,
    q.link_type,
    q.expires_at,
    q.used_at,
    q.created_at;
END;
$$;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.qr_share_links TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.consume_qr_share_token(TEXT) TO service_role;
