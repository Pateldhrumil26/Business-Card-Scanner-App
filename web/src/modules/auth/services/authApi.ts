import { supabase } from '../../../shared/lib/supabase';

export async function signInAdmin(identifier: string, password: string): Promise<void> {
  const raw = identifier.trim().toLowerCase();
  const resolvedEmail = raw.includes('@') ? raw : `${raw}@gmail.com`;

  const { data, error } = await supabase.auth.signInWithPassword({
    email: resolvedEmail,
    password,
  });

  if (error || !data.user) {
    throw new Error(error?.message ?? 'Invalid login credentials.');
  }

  const { data: profile, error: profErr } = await supabase
    .from('profiles')
    .select('role, is_active')
    .eq('id', data.user.id)
    .maybeSingle();

  if (profErr || !profile || profile.role !== 'admin' || !profile.is_active) {
    await supabase.auth.signOut();
    throw new Error('Access denied. Active Administrator account required.');
  }
}

export async function forgotPassword(identifier: string): Promise<void> {
  const { data, error } = await supabase.functions.invoke('admin-users', {
    body: {
      action: 'forgot_password',
      identifier: identifier.trim(),
    },
  });
  if (error) throw new Error(error.message || 'Failed to send temporary password.');
  const res = (data ?? {}) as Record<string, unknown>;
  if (res.success !== true) {
    throw new Error(String(res.message ?? 'Failed to send temporary password.'));
  }
}
