import { supabase } from '../../../shared/lib/supabase';
import { AdminDashboardStats } from '../../../shared/types/admin';

export async function fetchDashboardStats(): Promise<AdminDashboardStats> {
  const { data, error } = await supabase.rpc('get_admin_dashboard_stats');
  if (error) throw new Error(error.message);
  const raw = (data ?? {}) as Record<string, unknown>;
  const rawActivity = Array.isArray(raw.recentActivity) ? raw.recentActivity : [];
  return {
    totalUsers: Number(raw.totalUsers ?? 0),
    activeUsers: Number(raw.activeUsers ?? 0),
    totalScannedCards: Number(raw.totalScannedCards ?? 0),
    totalContacts: Number(raw.totalContacts ?? 0),
    recentScansCount: Number(raw.recentScansCount ?? 0),
    recentActivity: rawActivity.map((item) => {
      const r = item as Record<string, unknown>;
      return {
        id: String(r.id ?? ''),
        name: String(r.name ?? ''),
        email: String(r.email ?? ''),
        isActive: Boolean(r.isActive ?? r.is_active ?? true),
        totalCards: Number(r.scannedCardsCount ?? r.totalCards ?? r.total_cards ?? 0),
        lastActiveAt: r.latestScanDate
          ? String(r.latestScanDate)
          : r.lastActiveAt
          ? String(r.lastActiveAt)
          : r.last_active_at
          ? String(r.last_active_at)
          : null,
      };
    }),
  };
}
