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
    const shareId = String(body.shareId ?? '').trim();

    if (!shareId) {
      return jsonResponse({ success: false, message: 'shareId is required.' }, 400);
    }

    const { data: existing, error: fetchErr } = await adminClient
      .from('qr_share_links')
      .select('id, user_id, revoked_at')
      .eq('id', shareId)
      .maybeSingle();

    if (fetchErr || !existing) {
      return jsonResponse({ success: false, message: 'Share link not found.' }, 404);
    }
    if (String(existing.user_id) !== user.id) {
      return jsonResponse({ success: false, message: 'Forbidden: You do not own this share link.' }, 403);
    }

    if (existing.revoked_at) {
      return jsonResponse({ success: true, alreadyRevoked: true });
    }

    const { error: updateErr } = await adminClient
      .from('qr_share_links')
      .update({ revoked_at: new Date().toISOString() })
      .eq('id', shareId)
      .eq('user_id', user.id);

    if (updateErr) {
      return jsonResponse({ success: false, message: updateErr.message }, 500);
    }

    return jsonResponse({ success: true, shareId, revokedAt: new Date().toISOString() });
  } catch (err) {
    const msg = err instanceof Error ? err.message : 'Failed to revoke share link.';
    const status = msg.toLowerCase().includes('auth') || msg.toLowerCase().includes('token') ? 401 : 500;
    return jsonResponse({ success: false, message: msg }, status);
  }
});
