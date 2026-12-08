import { serve } from 'https://deno.land/std@0.168.0/http/server.ts';
import {
  corsHeaders,
  jsonResponse,
  requireAuthenticatedUser,
} from '../_shared/billing.ts';

serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const { user, adminClient } = await requireAuthenticatedUser(req);
    const keyId = Deno.env.get('RAZORPAY_KEY_ID')?.trim() ?? '';
    const keySecret = Deno.env.get('RAZORPAY_KEY_SECRET')?.trim() ?? '';

    if (!keyId || !keySecret) {
      return jsonResponse({ success: false, message: 'Razorpay is not configured on server.' }, 500);
    }

    const body = await req.json();
    const planId = String(body.planId ?? '').trim();
    const billingCycle = String(body.billingCycle ?? '').trim().toLowerCase();

    if (!planId || (billingCycle !== 'monthly' && billingCycle !== 'annual')) {
      return jsonResponse(
        { success: false, message: 'Valid planId and billingCycle (monthly/annual) are required.' },
        400,
      );
    }

    // Fetch authoritative active plan from PostgreSQL
    const { data: plan, error: planErr } = await adminClient
      .from('subscription_plans')
      .select('id, name, monthly_price, annual_price, is_active')
      .eq('id', planId)
      .maybeSingle();

    if (planErr || !plan || !plan.is_active) {
      return jsonResponse({ success: false, message: 'Selected plan is unavailable or inactive.' }, 404);
    }

    const authoritativeAmount = Number(
      billingCycle === 'annual' ? plan.annual_price : plan.monthly_price,
    );
    if (!Number.isFinite(authoritativeAmount) || authoritativeAmount <= 0) {
      return jsonResponse({ success: false, message: 'Invalid plan price configured.' }, 400);
    }

    const amountInPaise = Math.round(authoritativeAmount * 100);
    const basicAuth = btoa(`${keyId}:${keySecret}`);
    const receipt = `scanx_${user.id.slice(0, 8)}_${Date.now()}`;

    const rzpRes = await fetch('https://api.razorpay.com/v1/orders', {
      method: 'POST',
      headers: {
        Authorization: `Basic ${basicAuth}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        amount: amountInPaise,
        currency: 'INR',
        receipt,
        notes: {
          user_id: user.id,
          plan_id: plan.id,
          billing_cycle: billingCycle,
        },
      }),
    });

    const rzpJson = await rzpRes.json();
    if (!rzpRes.ok || !rzpJson?.id) {
      return jsonResponse(
        {
          success: false,
          message: rzpJson?.error?.description ?? 'Failed to create Razorpay order.',
        },
        400,
      );
    }

    // Record pending/created payment in PostgreSQL
    const { error: payInsertErr } = await adminClient.from('payments').insert({
      user_id: user.id,
      plan_id: plan.id,
      plan_name_snapshot: String(plan.name),
      billing_cycle: billingCycle,
      razorpay_order_id: String(rzpJson.id),
      amount: authoritativeAmount,
      currency: 'INR',
      status: 'created',
    });

    if (payInsertErr) {
      return jsonResponse({ success: false, message: payInsertErr.message }, 500);
    }

    return jsonResponse({
      success: true,
      orderId: String(rzpJson.id),
      amount: authoritativeAmount,
      amountInPaise,
      currency: 'INR',
      keyId,
      planName: String(plan.name),
      billingCycle,
    });
  } catch (err) {
    const msg = err instanceof Error ? err.message : 'Unexpected error.';
    const status = msg.includes('token') || msg.includes('authorization') ? 401 : 400;
    return jsonResponse({ success: false, message: msg }, status);
  }
});
