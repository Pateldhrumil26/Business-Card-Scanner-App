import { createClient, SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2';

export const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type, x-razorpay-signature, x-razorpay-event-id',
  'Access-Control-Allow-Methods': 'POST, GET, OPTIONS',
};

export function jsonResponse(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

export async function hmacSha256Hex(secret: string, message: string): Promise<string> {
  const enc = new TextEncoder();
  const key = await crypto.subtle.importKey(
    'raw',
    enc.encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const sig = await crypto.subtle.sign('HMAC', key, enc.encode(message));
  return Array.from(new Uint8Array(sig))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

export function timingSafeEqualHex(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

/**
 * Calendar-accurate UTC period addition (handles month-end & leap years; no 30/365 hardcoding).
 */
export function addBillingPeriodUtc(startUtc: Date, cycle: 'monthly' | 'annual'): Date {
  const year = startUtc.getUTCFullYear();
  const month = startUtc.getUTCMonth();
  const day = startUtc.getUTCDate();
  const hours = startUtc.getUTCHours();
  const minutes = startUtc.getUTCMinutes();
  const seconds = startUtc.getUTCSeconds();
  const ms = startUtc.getUTCMilliseconds();

  const targetMonth = cycle === 'annual' ? month : month + 1;
  const targetYear = cycle === 'annual' ? year + 1 : year;

  // Last day of target month in UTC
  const lastDayOfTargetMonth = new Date(Date.UTC(targetYear, targetMonth + 1, 0)).getUTCDate();
  const clampedDay = Math.min(day, lastDayOfTargetMonth);

  return new Date(Date.UTC(targetYear, targetMonth, clampedDay, hours, minutes, seconds, ms));
}

export async function syncUserEntitlements(
  adminClient: SupabaseClient,
  userId: string,
  features: string[],
  limits: Record<string, unknown>,
  validUntil: string | null,
  source: 'subscription' | 'manual' | 'free',
  billingCycle: 'monthly' | 'annual' = 'monthly',
): Promise<void> {
  const isAnnual = billingCycle === 'annual';
  const defaultLimit = isAnnual && typeof limits?.annual_scans === 'number'
    ? limits.annual_scans
    : typeof limits?.monthly_scans === 'number'
    ? limits.monthly_scans
    : null;
  const allKnownFeatures = Array.from(
    new Set([
      'batch_scanning',
      'advanced_excel_export',
      'premium_analytics',
      'expo_finder_access',
      'expo_reminders_save',
      ...features,
    ]),
  );

  const featureSet = new Set(features);
  const batchLimit = isAnnual && typeof limits?.annual_batch_limit === 'number'
    ? limits.annual_batch_limit
    : typeof limits?.batch_limit === 'number'
    ? limits.batch_limit
    : defaultLimit;
  const rows = allKnownFeatures.map((featureKey) => ({
    user_id: userId,
    feature_key: featureKey,
    is_enabled: featureSet.has(featureKey),
    usage_limit: featureSet.has(featureKey)
      ? (featureKey === 'batch_scanning'
          ? batchLimit
          : typeof limits?.[featureKey] === 'number'
          ? Number(limits[featureKey])
          : defaultLimit)
      : 0,
    valid_until: validUntil,
    source: featureSet.has(featureKey) ? source : 'free',
  }));

  await adminClient
    .from('user_entitlements')
    .upsert(rows, { onConflict: 'user_id,feature_key' });
}

export async function activateVerifiedPayment(
  adminClient: SupabaseClient,
  params: {
    paymentRow: Record<string, unknown>;
    razorpayPaymentId: string;
    paymentMethod: string;
    paidAtIso: string;
  },
): Promise<{ subscriptionId: string; expiryDate: string }> {
  const p = params.paymentRow;
  const userId = String(p.user_id);
  const planId = p.plan_id ? String(p.plan_id) : null;
  const billingCycle = String(p.billing_cycle) === 'annual' ? 'annual' : 'monthly';
  const amountPaid = Number(p.amount ?? 0);
  const planNameSnapshot = String(p.plan_name_snapshot ?? 'Premium Plan');

  // Idempotency: if payment already has an active subscription_id, return it
  if (String(p.status) === 'paid' && p.subscription_id) {
    const { data: existingSub } = await adminClient
      .from('subscriptions')
      .select('id, expiry_date')
      .eq('id', String(p.subscription_id))
      .maybeSingle();
    if (existingSub) {
      return {
        subscriptionId: String(existingSub.id),
        expiryDate: String(existingSub.expiry_date ?? ''),
      };
    }
  }

  // Fetch plan features & limits
  let features: string[] = [];
  let limits: Record<string, unknown> = {};
  if (planId) {
    const { data: plan } = await adminClient
      .from('subscription_plans')
      .select('features, limits, name')
      .eq('id', planId)
      .maybeSingle();
    if (plan) {
      features = Array.isArray(plan.features) ? plan.features.map(String) : [];
      limits = (plan.limits && typeof plan.limits === 'object') ? (plan.limits as Record<string, unknown>) : {};
    }
  }

  // Check if user has an existing active subscription to extend from, else start from now (UTC)
  const nowUtc = new Date();
  const { data: currentActive } = await adminClient
    .from('subscriptions')
    .select('id, expiry_date')
    .eq('user_id', userId)
    .eq('status', 'active')
    .gt('expiry_date', nowUtc.toISOString())
    .order('expiry_date', { ascending: false })
    .limit(1)
    .maybeSingle();

  const startDate = nowUtc;
  const periodBase = currentActive?.expiry_date
    ? new Date(String(currentActive.expiry_date))
    : nowUtc;
  const expiryDate = addBillingPeriodUtc(periodBase, billingCycle);

  // Mark previous active subscriptions as cancelled/superseded cleanly
  if (currentActive?.id) {
    await adminClient
      .from('subscriptions')
      .update({ status: 'cancelled' })
      .eq('id', String(currentActive.id));
  }

  const { data: newSub, error: subErr } = await adminClient
    .from('subscriptions')
    .insert({
      user_id: userId,
      plan_id: planId,
      plan_name_snapshot: planNameSnapshot,
      billing_cycle: billingCycle,
      amount_paid: amountPaid,
      currency: String(p.currency ?? 'INR'),
      status: 'active',
      start_date: startDate.toISOString(),
      expiry_date: expiryDate.toISOString(),
      is_manual: false,
    })
    .select('id, expiry_date')
    .single();

  if (subErr || !newSub) {
    throw new Error(subErr?.message ?? 'Failed to activate subscription.');
  }

  await adminClient
    .from('payments')
    .update({
      status: 'paid',
      razorpay_payment_id: params.razorpayPaymentId,
      payment_method: params.paymentMethod,
      paid_at: params.paidAtIso,
      subscription_id: newSub.id,
    })
    .eq('id', String(p.id));

  await syncUserEntitlements(
    adminClient,
    userId,
    features,
    limits,
    expiryDate.toISOString(),
    'subscription',
    billingCycle,
  );

  return {
    subscriptionId: String(newSub.id),
    expiryDate: String(newSub.expiry_date),
  };
}

export async function requireAuthenticatedUser(req: Request): Promise<{
  user: { id: string; email?: string };
  adminClient: SupabaseClient;
}> {
  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
  const supabaseAnonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';

  if (!supabaseUrl || !serviceRoleKey) {
    throw new Error('Server configuration error.');
  }

  const authHeader = req.headers.get('Authorization') ?? '';
  if (!authHeader) {
    throw new Error('Missing authorization header.');
  }

  const userClient = createClient(supabaseUrl, supabaseAnonKey, {
    global: { headers: { Authorization: authHeader } },
  });
  const { data, error } = await userClient.auth.getUser();
  if (error || !data?.user) {
    throw new Error('Invalid or expired token.');
  }

  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  return { user: { id: data.user.id, email: data.user.email }, adminClient };
}
