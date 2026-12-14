export type AdminDateRangePreset = 'all' | 'today' | 'yesterday' | 'last7Days' | 'last30Days' | 'custom';

export interface AdminRecentUserActivity {
  id: string;
  name: string;
  email: string;
  isActive: boolean;
  totalCards: number;
  lastActiveAt: string | null;
}

export interface AdminDashboardStats {
  totalUsers: number;
  activeUsers: number;
  totalScannedCards: number;
  totalContacts: number;
  recentScansCount: number;
  recentActivity: AdminRecentUserActivity[];
}

export interface AdminUserSummary {
  id: string;
  name: string;
  email: string;
  mobile: string;
  role: string;
  isActive: boolean;
  avatarUrl: string;
  geminiApiKey: string;
  planName: string;
  planStatus: string;
  totalCards: number;
  totalContacts: number;
  createdAt: string | null;
  lastActiveAt: string | null;
}

export interface ContactRecord {
  id: string;
  businessCardId: string | null;
  userId: string | null;
  personName: string;
  companyName: string;
  designation: string;
  phone: string;
  alternativePhone: string;
  email: string;
  website: string;
  address: string;
  city: string;
  state: string;
  country: string;
  gstNumber: string;
  servicesOffered: string;
  notes: string;
  createdAt: string | null;
}

export interface AdminScannedCardItem {
  cardId: string;
  userId: string;
  ownerName: string;
  ownerEmail: string;
  originalImage: string;
  backImage: string;
  processingStatus: string;
  createdAt: string | null;
  contact: ContactRecord | null;
}

export function mapContactRow(row: Record<string, unknown>): ContactRecord {
  return {
    id: String(row.id ?? ''),
    businessCardId: row.business_card_id ? String(row.business_card_id) : null,
    userId: row.user_id ? String(row.user_id) : null,
    personName: String(row.person_name ?? ''),
    companyName: String(row.company_name ?? ''),
    designation: String(row.designation ?? ''),
    phone: String(row.phone ?? ''),
    alternativePhone: String(row.alternative_phone ?? ''),
    email: String(row.email ?? ''),
    website: String(row.website ?? ''),
    address: String(row.address ?? ''),
    city: String(row.city ?? ''),
    state: String(row.state ?? ''),
    country: String(row.country ?? ''),
    gstNumber: String(row.gst_number ?? ''),
    servicesOffered: String(row.services_offered ?? ''),
    notes: String(row.notes ?? ''),
    createdAt: row.created_at ? String(row.created_at) : null,
  };
}

export function mapUserSummaryRow(row: Record<string, unknown>): AdminUserSummary {
  return {
    id: String(row.id ?? ''),
    name: String(row.name ?? ''),
    email: String(row.email ?? ''),
    mobile: String(row.mobile ?? ''),
    role: String(row.role ?? 'user'),
    isActive: Boolean(row.isActive ?? row.is_active ?? true),
    avatarUrl: String(row.avatarUrl ?? row.avatar_url ?? ''),
    geminiApiKey: String(row.geminiApiKey ?? row.gemini_api_key ?? ''),
    planName: String(row.planName ?? row.plan_name ?? 'Free'),
    planStatus: String(row.planStatus ?? row.plan_status ?? 'free'),
    totalCards: Number(row.totalCards ?? row.total_cards ?? 0),
    totalContacts: Number(row.totalContacts ?? row.total_contacts ?? 0),
    createdAt: row.createdAt
      ? String(row.createdAt)
      : row.created_at
      ? String(row.created_at)
      : null,
    lastActiveAt: row.lastActiveAt
      ? String(row.lastActiveAt)
      : row.last_active_at
      ? String(row.last_active_at)
      : null,
  };
}
