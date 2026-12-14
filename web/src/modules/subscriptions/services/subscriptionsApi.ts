import { supabase } from '../../../shared/lib/supabase';
import {
  BillingAuditLog,
  CustomerSubscriptionRow,
  PaymentRecord,
  SubscriptionDashboardStats,
  SubscriptionPlan,
} from '../types';

async function getAuthHeaders(): Promise<Record<string, string> | undefined> {
  const { data } = await supabase.auth.getSession();
  const token = data.session?.access_token;
  return token ? { Authorization: `Bearer ${token}` } : undefined;
}

function mapPlan(row: Record<string, unknown>): SubscriptionPlan {
  const rawLimits = (row.limits && typeof row.limits === 'object' ? row.limits : {}) as Record<string, unknown>;
  const limits: Record<string, number> = {};
  for (const [k, v] of Object.entries(rawLimits)) {
    const n = Number(v);
    if (Number.isFinite(n)) limits[k] = n;
  }
  return {
    id: String(row.id),
    name: String(row.name ?? ''),
    description: String(row.description ?? ''),
    monthlyPrice: Number(row.monthly_price ?? 0),
    annualPrice: Number(row.annual_price ?? 0),
    features: Array.isArray(row.features) ? row.features.map(String) : [],
    limits,
    isActive: Boolean(row.is_active ?? true),
    createdAt: String(row.created_at ?? ''),
    updatedAt: String(row.updated_at ?? ''),
  };
}

export async function fetchSubscriptionPlans(): Promise<SubscriptionPlan[]> {
  const { data, error } = await supabase
    .from('subscription_plans')
    .select('*')
    .order('created_at', { ascending: false });
  if (error) throw new Error(error.message);
  return ((data ?? []) as Array<Record<string, unknown>>).map(mapPlan);
}

export async function upsertSubscriptionPlan(
  plan: Omit<SubscriptionPlan, 'id' | 'createdAt' | 'updatedAt'> & { id?: string },
): Promise<SubscriptionPlan> {
  const payload = {
    name: plan.name.trim(),
    description: plan.description.trim(),
    monthly_price: plan.monthlyPrice,
    annual_price: plan.annualPrice,
    features: plan.features,
    limits: plan.limits,
    is_active: plan.isActive,
  };

  if (plan.id) {
    const { data, error } = await supabase
      .from('subscription_plans')
      .update(payload)
      .eq('id', plan.id)
      .select()
      .single();
    if (error) throw new Error(error.message);
    return mapPlan(data as Record<string, unknown>);
  }

  const { data, error } = await supabase
    .from('subscription_plans')
    .insert(payload)
    .select()
    .single();
  if (error) throw new Error(error.message);
  return mapPlan(data as Record<string, unknown>);
}

export async function deleteSubscriptionPlan(planId: string): Promise<void> {
  const { error } = await supabase
    .from('subscription_plans')
    .delete()
    .eq('id', planId);
  if (error) throw new Error(error.message);
}

export async function applyPlanFeaturesToSubscribers(planId: string): Promise<number> {
  const headers = await getAuthHeaders();
  const { data, error } = await supabase.functions.invoke('admin-manage-subscriptions', {
    headers,
    body: { action: 'apply_plan_features_to_subscribers', planId },
  });
  if (error) throw new Error(error.message);
  const res = (data ?? {}) as Record<string, unknown>;
  if (res.success !== true) throw new Error(String(res.message ?? 'Failed to apply features.'));
  return Number(res.updatedSubscribers ?? 0);
}

export async function fetchCustomerSubscriptions(): Promise<CustomerSubscriptionRow[]> {
  const [subsRes, profilesRes, paymentsRes] = await Promise.all([
    supabase.from('subscriptions').select('*, subscription_plans(name)').order('created_at', { ascending: false }),
    supabase.from('profiles').select('id, name, email, mobile'),
    supabase.from('payments').select('subscription_id, status').order('created_at', { ascending: false }),
  ]);

  if (subsRes.error) throw new Error(subsRes.error.message);

  const profileMap = new Map<string, { name: string; email: string; mobile: string }>();
  for (const p of (profilesRes.data ?? []) as Array<Record<string, unknown>>) {
    profileMap.set(String(p.id), {
      name: String(p.name ?? ''),
      email: String(p.email ?? ''),
      mobile: String(p.mobile ?? ''),
    });
  }

  const payStatusBySubId = new Map<string, string>();
  for (const pay of (paymentsRes.data ?? []) as Array<Record<string, unknown>>) {
    const sid = pay.subscription_id ? String(pay.subscription_id) : '';
    if (sid && !payStatusBySubId.has(sid)) {
      payStatusBySubId.set(sid, String(pay.status ?? 'paid'));
    }
  }

  return ((subsRes.data ?? []) as Array<Record<string, unknown>>).map((s) => {
    const subId = String(s.id);
    const uid = String(s.user_id);
    const prof = profileMap.get(uid);
    const isManual = Boolean(s.is_manual);
    const joinedPlan = s.subscription_plans as Record<string, unknown> | null;
    const rawPlanName = String(joinedPlan?.name ?? s.plan_name_snapshot ?? 'Free').trim();
    const resolvedPlanName =
      rawPlanName.toLowerCase() === 'scanx' ? 'ScanX Pro' : rawPlanName;
    const isFreePlan = resolvedPlanName.toLowerCase() === 'free';
    return {
      subscriptionId: subId,
      userId: uid,
      customerName: prof?.name || 'User',
      email: prof?.email || '',
      mobile: prof?.mobile || '',
      planId: s.plan_id ? String(s.plan_id) : null,
      currentPlan: resolvedPlanName,
      amountPaid: isFreePlan ? 0 : Number(s.amount_paid ?? 0),
      billingCycle: String(s.billing_cycle ?? 'monthly'),
      paymentStatus: isManual ? 'complimentary' : (payStatusBySubId.get(subId) ?? 'paid'),
      subscriptionStatus: String(s.status ?? 'active'),
      startDate: s.start_date ? String(s.start_date) : null,
      expiryDate: s.expiry_date ? String(s.expiry_date) : null,
      isManual,
      createdAt: String(s.created_at ?? ''),
    };
  });
}

export async function fetchPaymentHistory(): Promise<PaymentRecord[]> {
  const [payRes, profilesRes] = await Promise.all([
    supabase.from('payments').select('*').order('created_at', { ascending: false }),
    supabase.from('profiles').select('id, name, email'),
  ]);
  if (payRes.error) throw new Error(payRes.error.message);

  const profileMap = new Map<string, { name: string; email: string }>();
  for (const p of (profilesRes.data ?? []) as Array<Record<string, unknown>>) {
    profileMap.set(String(p.id), {
      name: String(p.name ?? ''),
      email: String(p.email ?? ''),
    });
  }

  return ((payRes.data ?? []) as Array<Record<string, unknown>>).map((r) => {
    const uid = String(r.user_id);
    const prof = profileMap.get(uid);
    return {
      id: String(r.id),
      userId: uid,
      customerName: prof?.name || 'User',
      email: prof?.email || '',
      planId: r.plan_id ? String(r.plan_id) : null,
      planName: String(r.plan_name_snapshot ?? ''),
      billingCycle: String(r.billing_cycle ?? 'monthly'),
      razorpayOrderId: String(r.razorpay_order_id ?? ''),
      razorpayPaymentId: String(r.razorpay_payment_id ?? ''),
      amount: Number(r.amount ?? 0),
      currency: String(r.currency ?? 'INR'),
      paymentMethod: String(r.payment_method ?? ''),
      status: String(r.status ?? 'created') as PaymentRecord['status'],
      paidAt: r.paid_at ? String(r.paid_at) : null,
      createdAt: String(r.created_at ?? ''),
    };
  });
}

export async function fetchSubscriptionDashboardStats(filters?: {
  from?: string;
  to?: string;
  status?: string;
}): Promise<SubscriptionDashboardStats> {
  const [subs, payments] = await Promise.all([
    fetchCustomerSubscriptions(),
    fetchPaymentHistory(),
  ]);

  const fromMs = filters?.from ? new Date(`${filters.from}T00:00:00`).getTime() : null;
  const toMs = filters?.to ? new Date(`${filters.to}T23:59:59.999`).getTime() : null;

  const filteredSubs = subs.filter((s) => {
    if (filters?.status && filters.status !== 'all' && s.subscriptionStatus !== filters.status) {
      return false;
    }
    const ts = new Date(s.createdAt).getTime();
    if (fromMs && ts < fromMs) return false;
    if (toMs && ts > toMs) return false;
    return true;
  });

  const filteredPayments = payments.filter((p) => {
    const ts = new Date(p.createdAt).getTime();
    if (fromMs && ts < fromMs) return false;
    if (toMs && ts > toMs) return false;
    return true;
  });

  const activeUsers = new Set(
    filteredSubs.filter((s) => s.subscriptionStatus === 'active').map((s) => s.userId),
  );

  const successful = filteredPayments.filter((p) => p.status === 'paid');
  const pending = filteredPayments.filter((p) => p.status === 'created' || p.status === 'pending');
  const failed = filteredPayments.filter((p) => p.status === 'failed');

  return {
    totalPremiumCustomers: activeUsers.size,
    activeSubscriptions: filteredSubs.filter((s) => s.subscriptionStatus === 'active').length,
    expiredSubscriptions: filteredSubs.filter((s) => s.subscriptionStatus === 'expired').length,
    pendingPayments: pending.length,
    successfulPayments: successful.length,
    failedPayments: failed.length,
    totalRevenue: successful.reduce((sum, p) => sum + p.amount, 0),
  };
}

export async function adminManageSubscription(body: Record<string, unknown>): Promise<Record<string, unknown>> {
  const headers = await getAuthHeaders();
  const { data, error } = await supabase.functions.invoke('admin-manage-subscriptions', {
    headers,
    body,
  });
  if (error) throw new Error(error.message);
  const res = (data ?? {}) as Record<string, unknown>;
  if (res.success !== true) throw new Error(String(res.message ?? 'Operation failed.'));
  return res;
}

export async function fetchUserSubscriptionTimeline(userId: string): Promise<{
  auditLogs: BillingAuditLog[];
  payments: PaymentRecord[];
}> {
  const res = await adminManageSubscription({ action: 'get_subscription_timeline', userId });
  const rawLogs = Array.isArray(res.auditLogs) ? res.auditLogs : [];
  const rawPays = Array.isArray(res.payments) ? res.payments : [];

  return {
    auditLogs: rawLogs.map((l) => {
      const r = l as Record<string, unknown>;
      return {
        id: String(r.id),
        adminUserId: r.admin_user_id ? String(r.admin_user_id) : null,
        targetUserId: String(r.target_user_id ?? ''),
        action: String(r.action ?? ''),
        reason: String(r.reason ?? ''),
        oldValues: (r.old_values ?? null) as Record<string, unknown> | null,
        newValues: (r.new_values ?? null) as Record<string, unknown> | null,
        createdAt: String(r.created_at ?? ''),
      };
    }),
    payments: rawPays.map((p) => {
      const r = p as Record<string, unknown>;
      return {
        id: String(r.id),
        userId: String(r.user_id ?? ''),
        customerName: '',
        email: '',
        planId: r.plan_id ? String(r.plan_id) : null,
        planName: String(r.plan_name_snapshot ?? ''),
        billingCycle: String(r.billing_cycle ?? 'monthly'),
        razorpayOrderId: String(r.razorpay_order_id ?? ''),
        razorpayPaymentId: String(r.razorpay_payment_id ?? ''),
        amount: Number(r.amount ?? 0),
        currency: String(r.currency ?? 'INR'),
        paymentMethod: String(r.payment_method ?? ''),
        status: String(r.status ?? 'created') as PaymentRecord['status'],
        paidAt: r.paid_at ? String(r.paid_at) : null,
        createdAt: String(r.created_at ?? ''),
      };
    }),
  };
}
