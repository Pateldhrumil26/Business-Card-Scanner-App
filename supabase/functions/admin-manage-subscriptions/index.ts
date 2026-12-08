import { serve } from 'https://deno.land/std@0.168.0/http/server.ts';
import {
  addBillingPeriodUtc,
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
    const { user: caller, adminClient } = await requireAuthenticatedUser(req);

    const { data: callerProfile } = await adminClient
      .from('profiles')
      .select('id, role, is_active')
      .eq('id', caller.id)
      .maybeSingle();

    if (!callerProfile || callerProfile.role !== 'admin' || !callerProfile.is_active) {
      return jsonResponse({ success: false, message: 'Forbidden: Admin privileges required.' }, 403);
    }

    const body = await req.json();
    const action = String(body.action ?? '').trim();

    if (action === 'extend_subscription') {
      const userId = String(body.userId ?? '').trim();
      const cycle = String(body.cycle ?? 'monthly') === 'annual' ? 'annual' : 'monthly';
      const customExpiry = body.customExpiryDate ? String(body.customExpiryDate) : null;
      const reason = String(body.reason ?? 'Admin extended subscription').trim();

      if (!userId) return jsonResponse({ success: false, message: 'userId is required.' }, 400);

      const { data: currentSub } = await adminClient
        .from('subscriptions')
        .select('*')
        .eq('user_id', userId)
        .order('created_at', { ascending: false })
        .limit(1)
        .maybeSingle();

      if (!currentSub) {
        return jsonResponse({ success: false, message: 'No subscription found to extend.' }, 404);
      }

      const now = new Date();
      const baseDate = currentSub.expiry_date && new Date(currentSub.expiry_date) > now
        ? new Date(currentSub.expiry_date)
        : now;
      const nextExpiry = customExpiry
        ? new Date(customExpiry)
        : addBillingPeriodUtc(baseDate, cycle);

      await adminClient
        .from('subscriptions')
        .update({
          status: 'active',
          expiry_date: nextExpiry.toISOString(),
        })
        .eq('id', currentSub.id);

      await adminClient
        .from('user_entitlements')
        .update({ is_enabled: true, valid_until: nextExpiry.toISOString() })
        .eq('user_id', userId)
        .eq('is_enabled', true);

      await adminClient.from('billing_audit_logs').insert({
        admin_user_id: caller.id,
        target_user_id: userId,
        action: 'extend_subscription',
        reason,
        old_values: { status: currentSub.status, expiry_date: currentSub.expiry_date },
        new_values: { status: 'active', expiry_date: nextExpiry.toISOString() },
      });

      return jsonResponse({ success: true, expiryDate: nextExpiry.toISOString() });
    }

    if (action === 'assign_complimentary') {
      const userId = String(body.userId ?? '').trim();
      const planId = String(body.planId ?? '').trim();
      const cycle = String(body.cycle ?? 'monthly') === 'annual' ? 'annual' : 'monthly';
      const reason = String(body.reason ?? 'Complimentary access granted by Admin').trim();

      if (!userId || !planId) {
        return jsonResponse({ success: false, message: 'userId and planId are required.' }, 400);
      }

      const { data: plan } = await adminClient
        .from('subscription_plans')
        .select('*')
        .eq('id', planId)
        .maybeSingle();

      if (!plan) return jsonResponse({ success: false, message: 'Plan not found.' }, 404);

      const now = new Date();
      const expiry = addBillingPeriodUtc(now, cycle);

      await adminClient
        .from('subscriptions')
        .update({ status: 'cancelled' })
        .eq('user_id', userId)
        .eq('status', 'active');

      const { data: newSub, error: subErr } = await adminClient
        .from('subscriptions')
        .insert({
          user_id: userId,
          plan_id: plan.id,
          plan_name_snapshot: String(plan.name),
          billing_cycle: 'complimentary',
          amount_paid: 0,
          currency: 'INR',
          status: 'active',
          start_date: now.toISOString(),
          expiry_date: expiry.toISOString(),
          is_manual: true,
        })
        .select()
        .single();

      if (subErr) return jsonResponse({ success: false, message: subErr.message }, 400);

      const features = Array.isArray(plan.features) ? plan.features.map(String) : [];
      const limits = (plan.limits && typeof plan.limits === 'object') ? (plan.limits as Record<string, unknown>) : {};
      await syncUserEntitlements(adminClient, userId, features, limits, expiry.toISOString(), 'manual');

      await adminClient.from('billing_audit_logs').insert({
        admin_user_id: caller.id,
        target_user_id: userId,
        action: 'assign_complimentary',
        reason,
        old_values: null,
        new_values: { plan_id: plan.id, plan_name: plan.name, expiry_date: expiry.toISOString() },
      });

      return jsonResponse({ success: true, subscription: newSub });
    }

    if (action === 'change_plan') {
      const userId = String(body.userId ?? '').trim();
      const planId = String(body.planId ?? '').trim();
      const reason = String(body.reason ?? 'Plan changed by Admin').trim();

      if (!userId || !planId) {
        return jsonResponse({ success: false, message: 'userId and planId are required.' }, 400);
      }

      const [{ data: plan }, { data: currentSub }] = await Promise.all([
        adminClient.from('subscription_plans').select('*').eq('id', planId).maybeSingle(),
        adminClient
          .from('subscriptions')
          .select('*')
          .eq('user_id', userId)
          .eq('status', 'active')
          .order('created_at', { ascending: false })
          .limit(1)
          .maybeSingle(),
      ]);

      if (!plan) return jsonResponse({ success: false, message: 'Plan not found.' }, 404);
      if (!currentSub) return jsonResponse({ success: false, message: 'No active subscription to update.' }, 404);

      await adminClient
        .from('subscriptions')
        .update({
          plan_id: plan.id,
          plan_name_snapshot: String(plan.name),
        })
        .eq('id', currentSub.id);

      const features = Array.isArray(plan.features) ? plan.features.map(String) : [];
      const limits = (plan.limits && typeof plan.limits === 'object') ? (plan.limits as Record<string, unknown>) : {};
      await syncUserEntitlements(
        adminClient,
        userId,
        features,
        limits,
        currentSub.expiry_date ? String(currentSub.expiry_date) : null,
        currentSub.is_manual ? 'manual' : 'subscription',
      );

      await adminClient.from('billing_audit_logs').insert({
        admin_user_id: caller.id,
        target_user_id: userId,
        action: 'change_plan',
        reason,
        old_values: { plan_id: currentSub.plan_id, plan_name: currentSub.plan_name_snapshot },
        new_values: { plan_id: plan.id, plan_name: plan.name },
      });

      return jsonResponse({ success: true });
    }

    if (action === 'revoke_manual') {
      const userId = String(body.userId ?? '').trim();
      const reason = String(body.reason ?? 'Manual premium access revoked by Admin').trim();
      if (!userId) return jsonResponse({ success: false, message: 'userId is required.' }, 400);

      const { data: activeManual } = await adminClient
        .from('subscriptions')
        .select('*')
        .eq('user_id', userId)
        .eq('status', 'active')
        .eq('is_manual', true);

      if (!activeManual || activeManual.length === 0) {
        return jsonResponse(
          { success: false, message: 'No active manual/complimentary subscription found.' },
          404,
        );
      }

      await adminClient
        .from('subscriptions')
        .update({ status: 'cancelled' })
        .eq('user_id', userId)
        .eq('status', 'active')
        .eq('is_manual', true);

      await syncUserEntitlements(adminClient, userId, [], {}, null, 'free');

      await adminClient.from('billing_audit_logs').insert({
        admin_user_id: caller.id,
        target_user_id: userId,
        action: 'revoke_manual',
        reason,
        old_values: { revoked_count: activeManual.length },
        new_values: { status: 'cancelled' },
      });

      return jsonResponse({ success: true });
    }

    if (action === 'apply_plan_features_to_subscribers') {
      const planId = String(body.planId ?? '').trim();
      if (!planId) return jsonResponse({ success: false, message: 'planId is required.' }, 400);

      const { data: plan } = await adminClient
        .from('subscription_plans')
        .select('*')
        .eq('id', planId)
        .maybeSingle();
      if (!plan) return jsonResponse({ success: false, message: 'Plan not found.' }, 404);

      const { data: activeSubs } = await adminClient
        .from('subscriptions')
        .select('user_id, expiry_date, is_manual')
        .eq('plan_id', planId)
        .eq('status', 'active');

      const features = Array.isArray(plan.features) ? plan.features.map(String) : [];
      const limits = (plan.limits && typeof plan.limits === 'object') ? (plan.limits as Record<string, unknown>) : {};

      for (const s of (activeSubs ?? [])) {
        await syncUserEntitlements(
          adminClient,
          String(s.user_id),
          features,
          limits,
          s.expiry_date ? String(s.expiry_date) : null,
          s.is_manual ? 'manual' : 'subscription',
        );
      }

      return jsonResponse({ success: true, updatedSubscribers: (activeSubs ?? []).length });
    }

    if (action === 'get_subscription_timeline') {
      const userId = String(body.userId ?? '').trim();
      if (!userId) return jsonResponse({ success: false, message: 'userId is required.' }, 400);

      const [logsRes, paymentsRes, subsRes] = await Promise.all([
        adminClient
          .from('billing_audit_logs')
          .select('*')
          .eq('target_user_id', userId)
          .order('created_at', { ascending: false }),
        adminClient
          .from('payments')
          .select('*')
          .eq('user_id', userId)
          .order('created_at', { ascending: false }),
        adminClient
          .from('subscriptions')
          .select('*')
          .eq('user_id', userId)
          .order('created_at', { ascending: false }),
      ]);

      return jsonResponse({
        success: true,
        auditLogs: logsRes.data ?? [],
        payments: paymentsRes.data ?? [],
        subscriptions: subsRes.data ?? [],
      });
    }

    return jsonResponse({ success: false, message: 'Unsupported action.' }, 400);
  } catch (err) {
    const msg = err instanceof Error ? err.message : 'Admin subscription action failed.';
    const status = msg.includes('token') || msg.includes('authorization') ? 401 : 400;
    return jsonResponse({ success: false, message: msg }, status);
  }
});
