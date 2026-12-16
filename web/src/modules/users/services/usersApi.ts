import { supabase } from '../../../shared/lib/supabase';
import {
  AdminDateRangePreset,
  AdminUserSummary,
  mapUserSummaryRow,
} from '../../../shared/types/admin';
import { resolveDateRange } from '../../../shared/utils/exportExcel';

async function getAuthHeaders(): Promise<Record<string, string> | undefined> {
  const { data } = await supabase.auth.getSession();
  const token = data.session?.access_token;
  return token ? { Authorization: `Bearer ${token}` } : undefined;
}

export async function fetchUsers(params: {
  search: string;
  status: string;
  datePreset: AdminDateRangePreset;
  customFrom?: string;
  customTo?: string;
  page: number;
  pageSize?: number;
}): Promise<{ users: AdminUserSummary[]; total: number }> {
  const pageSize = params.pageSize ?? 20;
  const range = resolveDateRange(params.datePreset, params.customFrom, params.customTo);
  const offset = (params.page - 1) * pageSize;

  const { data, error } = await supabase.rpc('get_admin_users_summary', {
    p_search: params.search.trim(),
    p_status: params.status,
    p_date_from: range?.start ?? null,
    p_date_to: range?.end ?? null,
    p_limit: pageSize,
    p_offset: offset,
  });

  if (error) throw new Error(error.message);
  const raw = (data ?? {}) as Record<string, unknown>;
  const rawUsers = Array.isArray(raw.users) ? raw.users : [];
  const mappedUsers = rawUsers.map((u) => mapUserSummaryRow(u as Record<string, unknown>));

  if (mappedUsers.length > 0) {
    try {
      const ids = mappedUsers.map((u) => u.id);
      const [profileRes, subsRes] = await Promise.all([
        supabase
          .from('profiles')
          .select('id, gemini_api_key, avatar_url')
          .in('id', ids),
        supabase
          .from('subscriptions')
          .select('user_id, plan_name_snapshot, status, created_at, subscription_plans(name)')
          .in('user_id', ids)
          .eq('status', 'active')
          .order('created_at', { ascending: false }),
      ]);

      const keyMap = new Map<string, string>();
      const avatarMap = new Map<string, string>();
      for (const kr of (profileRes.data ?? []) as Array<Record<string, unknown>>) {
        const id = String(kr.id);
        keyMap.set(id, String(kr.gemini_api_key ?? ''));
        avatarMap.set(id, String(kr.avatar_url ?? ''));
      }

      const planMap = new Map<string, { name: string; status: string }>();
      for (const sr of (subsRes.data ?? []) as Array<Record<string, unknown>>) {
        const uid = String(sr.user_id ?? '');
        if (!uid || planMap.has(uid)) continue;
        const joined = sr.subscription_plans as Record<string, unknown> | null;
        const pName = String(joined?.name ?? sr.plan_name_snapshot ?? '').trim();
        if (pName) {
          planMap.set(uid, { name: pName, status: String(sr.status ?? 'active') });
        }
      }

      for (const u of mappedUsers) {
        if (!u.geminiApiKey && keyMap.has(u.id)) {
          u.geminiApiKey = keyMap.get(u.id) ?? '';
        }
        if (!u.avatarUrl && avatarMap.has(u.id)) {
          u.avatarUrl = avatarMap.get(u.id) ?? '';
        }
        const sub = planMap.get(u.id);
        if (sub) {
          u.planName = sub.name;
          u.planStatus = sub.status;
        }
      }
    } catch {
      // ignore if column migration not yet applied
    }
  }

  return {
    total: Number(raw.total ?? 0),
    users: mappedUsers,
  };
}

export async function fetchAllUsersDropdown(): Promise<AdminUserSummary[]> {
  const { data, error } = await supabase
    .from('profiles')
    .select('id, name, email, mobile, role, is_active, created_at, last_active_at')
    .order('name', { ascending: true });
  if (error) throw new Error(error.message);
  return (data ?? []).map((u) => mapUserSummaryRow(u as Record<string, unknown>));
}

export async function fetchUserDetailsById(userId: string): Promise<AdminUserSummary | null> {
  const [profileRes, cardsCountRes, contactsCountRes] = await Promise.all([
    supabase.from('profiles').select('*').eq('id', userId).maybeSingle(),
    supabase.from('business_cards').select('id', { count: 'exact', head: true }).eq('user_id', userId),
    supabase.from('contacts').select('id', { count: 'exact', head: true }).eq('user_id', userId),
  ]);

  if (profileRes.error) throw new Error(profileRes.error.message);
  if (!profileRes.data) return null;
  return mapUserSummaryRow({
    ...(profileRes.data as Record<string, unknown>),
    totalCards: cardsCountRes.count ?? 0,
    totalContacts: contactsCountRes.count ?? 0,
  });
}

export async function createUser(payload: {
  name: string;
  email: string;
  mobile: string;
  password: string;
  geminiApiKey?: string;
}): Promise<{ emailSent: boolean; emailError?: string }> {
  const headers = await getAuthHeaders();
  const { data, error } = await supabase.functions.invoke('admin-users', {
    headers,
    body: {
      action: 'create_user',
      name: payload.name.trim(),
      email: payload.email.trim().toLowerCase(),
      mobile: payload.mobile.trim(),
      password: payload.password,
      geminiApiKey: (payload.geminiApiKey ?? '').trim(),
    },
  });

  if (error) throw new Error(error.message || 'Failed to create user.');
  const res = (data ?? {}) as Record<string, unknown>;
  if (res.success !== true) {
    throw new Error(String(res.message ?? 'Failed to create user.'));
  }
  return {
    emailSent: res.emailSent === true,
    emailError: res.emailError ? String(res.emailError) : undefined,
  };
}

export async function updateUser(payload: {
  userId: string;
  name: string;
  mobile: string;
  geminiApiKey?: string;
  isActive?: boolean;
}): Promise<void> {
  const headers = await getAuthHeaders();
  const { data, error } = await supabase.functions.invoke('admin-users', {
    headers,
    body: { action: 'update_user', ...payload },
  });
  if (error) throw new Error(error.message || 'Failed to update user.');
  const res = (data ?? {}) as Record<string, unknown>;
  if (res.success !== true) {
    throw new Error(String(res.message ?? 'Failed to update user.'));
  }
}

export async function toggleUserStatus(userId: string, isActive: boolean): Promise<void> {
  const headers = await getAuthHeaders();
  const { data, error } = await supabase.functions.invoke('admin-users', {
    headers,
    body: { action: 'toggle_status', userId, isActive },
  });
  if (error) throw new Error(error.message || 'Failed to update user status.');
  const res = (data ?? {}) as Record<string, unknown>;
  if (res.success !== true) {
    throw new Error(String(res.message ?? 'Failed to update user status.'));
  }
}

export async function resendUserCredentials(
  userId: string,
  password: string,
): Promise<{ emailSent: boolean; emailError?: string }> {
  const headers = await getAuthHeaders();
  const { data, error } = await supabase.functions.invoke('admin-users', {
    headers,
    body: { action: 'resend_credentials', userId, password: password.trim() },
  });
  if (error) throw new Error(error.message || 'Failed to resend login email.');
  const res = (data ?? {}) as Record<string, unknown>;
  if (res.success !== true) {
    throw new Error(String(res.message ?? 'Failed to resend login email.'));
  }
  return {
    emailSent: res.emailSent === true,
    emailError: res.emailError ? String(res.emailError) : undefined,
  };
}
