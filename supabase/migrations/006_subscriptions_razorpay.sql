-- ============================================================================
-- 006_subscriptions_razorpay.sql
-- ScanX Admin-Managed Premium Plans, Razorpay Payments, Entitlements & Cron
-- ============================================================================

-- 1. SUBSCRIPTION PLANS TABLE
CREATE TABLE IF NOT EXISTS public.subscription_plans (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  name TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  monthly_price NUMERIC(10, 2) NOT NULL CHECK (monthly_price >= 0),
  annual_price NUMERIC(10, 2) NOT NULL CHECK (annual_price >= 0),
  features JSONB NOT NULL DEFAULT '[]'::jsonb,
  limits JSONB NOT NULL DEFAULT '{}'::jsonb,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_subscription_plans_active ON public.subscription_plans(is_active);

-- 2. SUBSCRIPTIONS TABLE (Stores historical price & cycle per purchase)
CREATE TABLE IF NOT EXISTS public.subscriptions (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  plan_id UUID REFERENCES public.subscription_plans(id) ON DELETE SET NULL,
  plan_name_snapshot TEXT NOT NULL DEFAULT '',
  billing_cycle TEXT NOT NULL CHECK (billing_cycle IN ('monthly', 'annual', 'complimentary')),
  amount_paid NUMERIC(10, 2) NOT NULL DEFAULT 0 CHECK (amount_paid >= 0),
  currency TEXT NOT NULL DEFAULT 'INR',
  status TEXT NOT NULL DEFAULT 'pending'
    CHECK (status IN ('free', 'pending', 'active', 'expired', 'cancelled')),
  start_date TIMESTAMPTZ,
  expiry_date TIMESTAMPTZ,
  is_manual BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_subscriptions_user_status ON public.subscriptions(user_id, status);
CREATE INDEX IF NOT EXISTS idx_subscriptions_expiry ON public.subscriptions(status, expiry_date);

-- 3. PAYMENTS TABLE
CREATE TABLE IF NOT EXISTS public.payments (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  subscription_id UUID REFERENCES public.subscriptions(id) ON DELETE SET NULL,
  plan_id UUID REFERENCES public.subscription_plans(id) ON DELETE SET NULL,
  plan_name_snapshot TEXT NOT NULL DEFAULT '',
  billing_cycle TEXT NOT NULL DEFAULT 'monthly',
  razorpay_order_id TEXT NOT NULL UNIQUE,
  razorpay_payment_id TEXT UNIQUE,
  amount NUMERIC(10, 2) NOT NULL CHECK (amount >= 0),
  currency TEXT NOT NULL DEFAULT 'INR',
  payment_method TEXT DEFAULT '',
  status TEXT NOT NULL DEFAULT 'created'
    CHECK (status IN ('created', 'pending', 'paid', 'failed', 'refunded')),
  paid_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_payments_user_created ON public.payments(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_payments_status ON public.payments(status);
CREATE INDEX IF NOT EXISTS idx_payments_order_id ON public.payments(razorpay_order_id);

-- 4. USER ENTITLEMENTS TABLE (Authoritative feature flags & usage limits)
CREATE TABLE IF NOT EXISTS public.user_entitlements (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  feature_key TEXT NOT NULL,
  is_enabled BOOLEAN NOT NULL DEFAULT FALSE,
  usage_limit INT,
  valid_until TIMESTAMPTZ,
  source TEXT NOT NULL DEFAULT 'subscription'
    CHECK (source IN ('subscription', 'manual', 'free')),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (user_id, feature_key)
);

CREATE INDEX IF NOT EXISTS idx_user_entitlements_user ON public.user_entitlements(user_id);

-- 5. SUBSCRIPTION EVENTS TABLE (Idempotent webhook & lifecycle event log)
CREATE TABLE IF NOT EXISTS public.subscription_events (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  event_id TEXT NOT NULL UNIQUE,
  event_type TEXT NOT NULL,
  payload JSONB NOT NULL DEFAULT '{}'::jsonb,
  processing_status TEXT NOT NULL DEFAULT 'processed',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 6. BILLING AUDIT LOGS TABLE (Immutable admin audit trail)
CREATE TABLE IF NOT EXISTS public.billing_audit_logs (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  admin_user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  target_user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  action TEXT NOT NULL,
  reason TEXT NOT NULL DEFAULT '',
  old_values JSONB,
  new_values JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_billing_audit_target ON public.billing_audit_logs(target_user_id, created_at DESC);

-- 7. UPDATED_AT TRIGGERS
DROP TRIGGER IF EXISTS update_subscription_plans_updated_at ON public.subscription_plans;
CREATE TRIGGER update_subscription_plans_updated_at
  BEFORE UPDATE ON public.subscription_plans
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

DROP TRIGGER IF EXISTS update_subscriptions_updated_at ON public.subscriptions;
CREATE TRIGGER update_subscriptions_updated_at
  BEFORE UPDATE ON public.subscriptions
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

DROP TRIGGER IF EXISTS update_user_entitlements_updated_at ON public.user_entitlements;
CREATE TRIGGER update_user_entitlements_updated_at
  BEFORE UPDATE ON public.user_entitlements
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- 8. ROW LEVEL SECURITY POLICIES
ALTER TABLE public.subscription_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subscriptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_entitlements ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subscription_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.billing_audit_logs ENABLE ROW LEVEL SECURITY;

-- Plans: authenticated users can read active plans; admins can read/manage all plans
DROP POLICY IF EXISTS "Users can view active plans" ON public.subscription_plans;
CREATE POLICY "Users can view active plans"
  ON public.subscription_plans FOR SELECT
  TO authenticated
  USING (is_active = TRUE OR public.is_admin());

DROP POLICY IF EXISTS "Admins can manage plans" ON public.subscription_plans;
CREATE POLICY "Admins can manage plans"
  ON public.subscription_plans FOR ALL
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- Subscriptions: users can ONLY read own; admins can read all; writes via service_role Edge Functions
DROP POLICY IF EXISTS "Users can view own subscriptions" ON public.subscriptions;
CREATE POLICY "Users can view own subscriptions"
  ON public.subscriptions FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id OR public.is_admin());

-- Payments: users can ONLY read own; admins can read all; writes via service_role Edge Functions
DROP POLICY IF EXISTS "Users can view own payments" ON public.payments;
CREATE POLICY "Users can view own payments"
  ON public.payments FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id OR public.is_admin());

-- User Entitlements: users can ONLY read own; admins can read all; writes via service_role Edge Functions
DROP POLICY IF EXISTS "Users can view own entitlements" ON public.user_entitlements;
CREATE POLICY "Users can view own entitlements"
  ON public.user_entitlements FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id OR public.is_admin());

-- Subscription Events & Billing Audit Logs: Admins only
DROP POLICY IF EXISTS "Admins can view subscription events" ON public.subscription_events;
CREATE POLICY "Admins can view subscription events"
  ON public.subscription_events FOR SELECT
  TO authenticated
  USING (public.is_admin());

DROP POLICY IF EXISTS "Admins can view billing audit logs" ON public.billing_audit_logs;
CREATE POLICY "Admins can view billing audit logs"
  ON public.billing_audit_logs FOR SELECT
  TO authenticated
  USING (public.is_admin());

-- Grants
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO service_role;
GRANT SELECT ON public.subscription_plans, public.subscriptions, public.payments, public.user_entitlements TO authenticated;
GRANT INSERT, UPDATE, DELETE ON public.subscription_plans TO authenticated;
GRANT SELECT ON public.subscription_events, public.billing_audit_logs TO authenticated;

-- 9. CALENDAR-ACCURATE UTC BILLING PERIOD HELPER (NO HARDCODED 30/365 DAYS)
CREATE OR REPLACE FUNCTION public.add_billing_period_utc(
  p_start TIMESTAMPTZ,
  p_cycle TEXT
)
RETURNS TIMESTAMPTZ AS $$
BEGIN
  IF p_cycle = 'annual' THEN
    RETURN ((p_start AT TIME ZONE 'UTC') + INTERVAL '1 year') AT TIME ZONE 'UTC';
  ELSE
    RETURN ((p_start AT TIME ZONE 'UTC') + INTERVAL '1 month') AT TIME ZONE 'UTC';
  END IF;
END;
$$ LANGUAGE plpgsql IMMUTABLE;

-- 10. AUTOMATIC SUBSCRIPTION EXPIRY FUNCTION (PRESERVES ALL USER DATA, CARDS, CONTACTS & PAYMENTS)
CREATE OR REPLACE FUNCTION public.expire_overdue_subscriptions()
RETURNS INT AS $$
DECLARE
  v_expired_count INT := 0;
BEGIN
  WITH expired_rows AS (
    UPDATE public.subscriptions
    SET status = 'expired',
        updated_at = NOW()
    WHERE status = 'active'
      AND expiry_date IS NOT NULL
      AND expiry_date <= NOW()
    RETURNING id, user_id
  )
  SELECT COUNT(*) INTO v_expired_count FROM expired_rows;

  -- Disable expired entitlements for users who have no other active subscription
  UPDATE public.user_entitlements ue
  SET is_enabled = FALSE,
      source = 'free',
      updated_at = NOW()
  WHERE ue.is_enabled = TRUE
    AND (ue.valid_until IS NULL OR ue.valid_until <= NOW())
    AND NOT EXISTS (
      SELECT 1 FROM public.subscriptions s
      WHERE s.user_id = ue.user_id
        AND s.status = 'active'
        AND (s.expiry_date IS NULL OR s.expiry_date > NOW())
    );

  RETURN v_expired_count;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Schedule hourly automatic expiry via pg_cron (if pg_cron extension is enabled)
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    PERFORM cron.unschedule('scanx-expire-subscriptions');
    PERFORM cron.schedule(
      'scanx-expire-subscriptions',
      '0 * * * *',
      'SELECT public.expire_overdue_subscriptions();'
    );
  END IF;
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE 'pg_cron not enabled yet; enable pg_cron in Supabase Dashboard to schedule hourly expiry.';
END $$;

-- 11. SEED DEFAULT SAMPLE PLAN (EDITABLE VIA ADMIN PANEL)
INSERT INTO public.subscription_plans (name, description, monthly_price, annual_price, features, limits, is_active)
SELECT
  'ScanX Pro',
  'Advanced business card scanning and contact management for professionals and sales teams.',
  299.00,
  2499.00,
  '["advanced_ai_extraction", "batch_scanning", "advanced_excel_export", "premium_analytics", "advanced_contact_filters", "dashboard_customization"]'::jsonb,
  '{"monthly_scans": 500, "batch_limit": 25}'::jsonb,
  TRUE
WHERE NOT EXISTS (SELECT 1 FROM public.subscription_plans WHERE name = 'ScanX Pro');
