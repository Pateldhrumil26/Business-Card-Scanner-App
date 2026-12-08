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
    const body = await req.json().catch(() => ({}));
    const page = Math.max(1, Number(body.page ?? 1));
    const pageSize = Math.min(50, Math.max(1, Number(body.pageSize ?? 20)));
    const from = (page - 1) * pageSize;
    const to = from + pageSize - 1;

    const { data, error, count } = await adminClient
      .from('qr_share_links')
      .select('id, category, title, shared_data, link_type, expires_at, used_at, revoked_at, created_at', {
        count: 'exact',
      })
      .eq('user_id', user.id)
      .order('created_at', { ascending: false })
      .range(from, to);

    if (error) {
      return jsonResponse({ success: false, message: error.message }, 500);
    }

    return jsonResponse({
      success: true,
      items: data ?? [],
      total: count ?? 0,
      page,
      pageSize,
    });
  } catch (err) {
    const msg = err instanceof Error ? err.message : 'Failed to list share links.';
    const status = msg.toLowerCase().includes('auth') || msg.toLowerCase().includes('token') ? 401 : 500;
    return jsonResponse({ success: false, message: msg }, status);
  }
});
