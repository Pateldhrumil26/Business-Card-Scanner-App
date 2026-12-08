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
        .select('*, subscription_plans(id, name, description, features, limits)')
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

    return jsonResponse({
      success: true,
      subscription: subRes.data ?? null,
      entitlements: entRes.data ?? [],
      payments: payRes.data ?? [],
    });
  } catch (err) {
    const msg = err instanceof Error ? err.message : 'Failed to fetch subscription.';
    const status = msg.includes('token') || msg.includes('authorization') ? 401 : 400;
    return jsonResponse({ success: false, message: msg }, status);
  }
});
