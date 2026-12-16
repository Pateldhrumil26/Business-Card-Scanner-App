import { serve } from 'https://deno.land/std@0.168.0/http/server.ts';
import {
  corsHeaders,
  jsonResponse,
  requireAuthenticatedUser,
  syncUserEntitlements,
} from '../_shared/billing.ts';

serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const { user, adminClient } = await requireAuthenticatedUser(req);
    const nowIso = new Date().toISOString();

    // Auto-expire overdue active subscriptions for this user
    const { data: overdue } = await adminClient
      .from('subscriptions')
      .select('id')
      .eq('user_id', user.id)
      .eq('status', 'active')
      .lte('expiry_date', nowIso);

    if (overdue && overdue.length > 0) {
      await adminClient
        .from('subscriptions')
        .update({ status: 'expired' })
        .eq('user_id', user.id)
        .eq('status', 'active')
        .lte('expiry_date', nowIso);

      await syncUserEntitlements(adminClient, user.id, [], {}, null, 'free');
    }

    // Fetch latest subscription + plan + entitlements + payment history
    const [subRes, entRes, payRes] = await Promise.all([
      adminClient
        .from('subscriptions')
        .select('*, subscription_plans(id, name, description, monthly_price, features, limits)')
        .eq('user_id', user.id)
        .order('created_at', { ascending: false })
        .limit(1)
        .maybeSingle(),
      adminClient
        .from('user_entitlements')
        .select('*')
        .eq('user_id', user.id)
        .eq('is_enabled', true),
      adminClient
        .from('payments')
        .select('*')
        .eq('user_id', user.id)
        .order('created_at', { ascending: false })
        .limit(20),
    ]);

    const validKeys = new Set([
      'batch_scanning',
      'advanced_excel_export',
      'premium_analytics',
      'expo_finder_access',
      'expo_reminders_save',
    ]);
    const activeSub = subRes.data && subRes.data.status === 'active' ? subRes.data : null;
    const activePlanPrice = Number((activeSub?.subscription_plans as Record<string, unknown> | null)?.monthly_price ?? activeSub?.amount_paid ?? 0);
    const isFreeTier = !activeSub || (activePlanPrice <= 0 && activeSub.is_manual !== true);

    let resolvedEntitlements = (entRes.data ?? []).filter((e: Record<string, unknown>) =>
      validKeys.has(String(e.feature_key ?? '')),
    );

    // When the user is on the Free tier (no active paid/manual subscription),
    // always resolve entitlements from the active Free (₹0) plan.
    if (isFreeTier) {
      const { data: freePlan } = await adminClient
        .from('subscription_plans')
        .select('features, limits')
        .eq('is_active', true)
        .eq('monthly_price', 0)
        .order('created_at', { ascending: true })
        .limit(1)
        .maybeSingle();

      if (freePlan) {
        const freeFeatures = Array.isArray(freePlan.features)
          ? freePlan.features.map(String).filter((k) => validKeys.has(k))
          : [];
        const freeLimits = (freePlan.limits && typeof freePlan.limits === 'object')
          ? (freePlan.limits as Record<string, unknown>)
          : {};
        const monthlyLimit = typeof freeLimits.monthly_scans === 'number'
          ? freeLimits.monthly_scans
          : 15;
        const batchLimit = typeof freeLimits.batch_limit === 'number'
          ? freeLimits.batch_limit
          : 1;

        resolvedEntitlements = freeFeatures.map((key) => ({
          feature_key: key,
          is_enabled: true,
          usage_limit: key === 'batch_scanning' ? batchLimit : monthlyLimit,
          valid_until: null,
          source: 'free',
        }));
      } else {
        resolvedEntitlements = [];
      }
    }

    return jsonResponse({
      success: true,
      subscription: subRes.data ?? null,
      entitlements: resolvedEntitlements,
      payments: payRes.data ?? [],
    });
  } catch (err) {
    const msg = err instanceof Error ? err.message : 'Failed to fetch subscription.';
    const status = msg.includes('token') || msg.includes('authorization') ? 401 : 400;
    return jsonResponse({ success: false, message: msg }, status);
  }
});
