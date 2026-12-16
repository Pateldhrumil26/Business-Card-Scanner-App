import { supabase } from '../../../shared/lib/supabase';
import {
  AdminDateRangePreset,
  AdminScannedCardItem,
  ContactRecord,
  mapContactRow,
} from '../../../shared/types/admin';
import { resolveDateRange } from '../../../shared/utils/exportExcel';

export async function fetchScannedCards(params: {
  search: string;
  userId: string | null;
  status: string;
  datePreset: AdminDateRangePreset;
  customFrom?: string;
  customTo?: string;
  sortDescending: boolean;
  page: number;
  pageSize?: number;
}): Promise<{ cards: AdminScannedCardItem[]; total: number }> {
  const pageSize = params.pageSize ?? 20;
  const range = resolveDateRange(params.datePreset, params.customFrom, params.customTo);
  const term = params.search.trim();

  let matchedCardIds: string[] = [];
  let matchedUserIds: string[] = [];

  const safeTerm = term.replace(/[,()]/g, ' ').trim();
  if (safeTerm) {
    const like = `%${safeTerm}%`;
    const [contactsRes, profilesRes] = await Promise.all([
      supabase
        .from('contacts')
        .select('business_card_id')
        .or(`person_name.ilike.${like},company_name.ilike.${like},phone.ilike.${like},email.ilike.${like}`),
      supabase
        .from('profiles')
        .select('id')
        .or(`name.ilike.${like},email.ilike.${like}`),
    ]);

    matchedCardIds = ((contactsRes.data ?? []) as Array<Record<string, unknown>>)
      .map((r) => String(r.business_card_id ?? ''))
      .filter(Boolean);
    matchedUserIds = ((profilesRes.data ?? []) as Array<Record<string, unknown>>)
      .map((r) => String(r.id ?? ''))
      .filter(Boolean);
  }

  let query = supabase
    .from('business_cards')
    .select('id, user_id, original_image, back_image, processing_status, created_at', {
      count: 'exact',
    });

  if (params.userId) query = query.eq('user_id', params.userId);
  if (params.status && params.status !== 'all') query = query.eq('processing_status', params.status);
  if (range) query = query.gte('created_at', range.start).lte('created_at', range.end);

  if (safeTerm) {
    const parts = [`extracted_text.ilike.%${safeTerm}%`];
    if (matchedCardIds.length > 0) parts.push(`id.in.(${matchedCardIds.join(',')})`);
    if (matchedUserIds.length > 0) parts.push(`user_id.in.(${matchedUserIds.join(',')})`);
    query = query.or(parts.join(','));
  }

  const from = (params.page - 1) * pageSize;
  const to = from + pageSize - 1;

  const { data: cardRows, count, error } = await query
    .order('created_at', { ascending: !params.sortDescending })
    .range(from, to);

  if (error) throw new Error(error.message);

  const rows = (cardRows ?? []) as Array<Record<string, unknown>>;
  if (rows.length === 0) return { cards: [], total: count ?? 0 };

  const cardIds = rows.map((r) => String(r.id));
  const userIds = Array.from(new Set(rows.map((r) => String(r.user_id))));

  const [contactsJoin, profilesJoin] = await Promise.all([
    supabase.from('contacts').select('*').in('business_card_id', cardIds),
    supabase.from('profiles').select('id, name, email').in('id', userIds),
  ]);

  const contactByCardId = new Map<string, ContactRecord>();
  for (const row of (contactsJoin.data ?? []) as Array<Record<string, unknown>>) {
    const cid = row.business_card_id ? String(row.business_card_id) : '';
    if (cid && !contactByCardId.has(cid)) {
      contactByCardId.set(cid, mapContactRow(row));
    }
  }

  const profileById = new Map<string, { name: string; email: string }>();
  for (const row of (profilesJoin.data ?? []) as Array<Record<string, unknown>>) {
    profileById.set(String(row.id), {
      name: String(row.name ?? ''),
      email: String(row.email ?? ''),
    });
  }

  const cards: AdminScannedCardItem[] = rows.map((r) => {
    const cardId = String(r.id);
    const userId = String(r.user_id);
    const owner = profileById.get(userId);
    return {
      cardId,
      userId,
      ownerName: owner?.name ?? '',
      ownerEmail: owner?.email ?? '',
      originalImage: String(r.original_image ?? ''),
      backImage: String(r.back_image ?? ''),
      processingStatus: String(r.processing_status ?? 'completed'),
      createdAt: r.created_at ? String(r.created_at) : null,
      contact: contactByCardId.get(cardId) ?? null,
    };
  });

  return { cards, total: count ?? cards.length };
}

export async function fetchAllContactsForExport(
  userId?: string | null,
  filters?: {
    search?: string;
    status?: string;
    datePreset?: AdminDateRangePreset;
    customFrom?: string;
    customTo?: string;
  },
): Promise<ContactRecord[]> {
  const hasCardFilters =
    Boolean(filters?.search?.trim()) ||
    Boolean(filters?.status && filters.status !== 'all') ||
    Boolean(filters?.datePreset && filters.datePreset !== 'all');

  if (hasCardFilters && filters) {
    const res = await fetchScannedCards({
      search: filters.search ?? '',
      userId: userId ?? null,
      status: filters.status ?? 'all',
      datePreset: filters.datePreset ?? 'all',
      customFrom: filters.customFrom,
      customTo: filters.customTo,
      sortDescending: true,
      page: 1,
      pageSize: 5000,
    });
    return res.cards
      .map((c) => c.contact)
      .filter((c): c is ContactRecord => c !== null);
  }

  let query = supabase.from('contacts').select('*');
  if (userId) query = query.eq('user_id', userId);
  const { data, error } = await query.order('created_at', { ascending: false });
  if (error) throw new Error(error.message);
  return ((data ?? []) as Array<Record<string, unknown>>).map(mapContactRow);
}
