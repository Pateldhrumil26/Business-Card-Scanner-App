-- ============================================================================
-- Migration 016: 3-Tier Subscription Plans (Free ₹0, Starter ₹50, ScanX Pro ₹100)
-- ============================================================================
-- Seeds/updates the 3 standard plans editable from Admin Panel -> Premium Plans
-- and Admin Panel -> Premium Features.
-- ============================================================================

-- Remove legacy ₹299 'ScanX' plan if present so only the 3 plans remain
DELETE FROM public.subscription_plans
WHERE LOWER(name) = 'scanx' AND monthly_price = 299.00;

-- 1. Free Plan (₹0)
INSERT INTO public.subscription_plans (
  name,
  description,
  monthly_price,
  annual_price,
  features,
  limits,
  is_active
)
SELECT
  'Free',
  'For casual users testing single business card scanning.',
  0.00,
  0.00,
  '[]'::jsonb,
  '{"monthly_scans": 15, "batch_limit": 1}'::jsonb,
  TRUE
WHERE NOT EXISTS (
  SELECT 1 FROM public.subscription_plans WHERE LOWER(name) = 'free'
);

-- 2. Starter Plan (₹50/mo, ₹499/yr)
INSERT INTO public.subscription_plans (
  name,
  description,
  monthly_price,
  annual_price,
  features,
  limits,
  is_active
)
SELECT
  'Starter',
  'For freelancers, solo founders & regular event visitors.',
  50.00,
  499.00,
  '["batch_scanning", "premium_analytics", "expo_finder_access"]'::jsonb,
  '{"monthly_scans": 100, "batch_limit": 10}'::jsonb,
  TRUE
WHERE NOT EXISTS (
  SELECT 1 FROM public.subscription_plans WHERE LOWER(name) = 'starter'
);

-- 3. ScanX Pro Plan (₹100/mo, ₹999/yr)
UPDATE public.subscription_plans
SET
  description = 'Full power for sales teams, exhibitors & heavy networkers.',
  monthly_price = 100.00,
  annual_price = 999.00,
  features = '["batch_scanning", "advanced_excel_export", "premium_analytics", "expo_finder_access", "expo_reminders_save"]'::jsonb,
  limits = '{"monthly_scans": 500, "batch_limit": 25}'::jsonb,
  is_active = TRUE
WHERE LOWER(name) = 'scanx pro';

INSERT INTO public.subscription_plans (
  name,
  description,
  monthly_price,
  annual_price,
  features,
  limits,
  is_active
)
SELECT
  'ScanX Pro',
  'Full power for sales teams, exhibitors & heavy networkers.',
  100.00,
  999.00,
  '["batch_scanning", "advanced_excel_export", "premium_analytics", "expo_finder_access", "expo_reminders_save"]'::jsonb,
  '{"monthly_scans": 500, "batch_limit": 25}'::jsonb,
  TRUE
WHERE NOT EXISTS (
  SELECT 1 FROM public.subscription_plans WHERE LOWER(name) = 'scanx pro'
);

-- Normalize any legacy 'ScanX' snapshot names to 'ScanX Pro'
UPDATE public.subscriptions
SET plan_name_snapshot = 'ScanX Pro'
WHERE LOWER(plan_name_snapshot) = 'scanx';

UPDATE public.payments
SET plan_name_snapshot = 'ScanX Pro'
WHERE LOWER(plan_name_snapshot) = 'scanx';
