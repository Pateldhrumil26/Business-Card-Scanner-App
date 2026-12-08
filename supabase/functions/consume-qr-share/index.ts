import { serve } from 'https://deno.land/std@0.168.0/http/server.ts';
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import { corsHeaders, jsonResponse } from '../_shared/billing.ts';

async function sha256Hex(input: string): Promise<string> {
  const data = new TextEncoder().encode(input);
  const hash = await crypto.subtle.digest('SHA-256', data);
  return Array.from(new Uint8Array(hash), (b) => b.toString(16).padStart(2, '0')).join('');
}

serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const body = await req.json().catch(() => ({}));
    const token = String(body.token ?? '').trim();

    if (!token || token.length < 16 || token.length > 256) {
      return jsonResponse({ success: false, status: 'invalid', message: 'Invalid share token.' }, 400);
    }

    const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
    const adminClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const tokenHash = await sha256Hex(token);

    // Atomic one-time consumption in PostgreSQL
    const { data: consumedRows, error: rpcErr } = await adminClient.rpc(
      'consume_qr_share_token',
      { p_token_hash: tokenHash },
    );

    if (!rpcErr && Array.isArray(consumedRows) && consumedRows.length > 0) {
      const row = consumedRows[0];
      return jsonResponse({
        success: true,
        status: 'consumed',
        linkType: row.link_type,
        title: row.title,
        category: row.category,
        sharedData: row.shared_data,
        expiresAt: row.expires_at,
        usedAt: row.used_at,
        createdAt: row.created_at,
      });
    }

    // Inspect reason if atomic update returned 0 rows
    const { data: existing } = await adminClient
      .from('qr_share_links')
      .select('revoked_at, expires_at, used_at, link_type')
      .eq('token_hash', tokenHash)
      .maybeSingle();

    if (!existing) {
      return jsonResponse({ success: false, status: 'not_found', message: 'Share link not found.' }, 404);
    }
    if (existing.revoked_at) {
      return jsonResponse({ success: false, status: 'revoked', message: 'This share link has been revoked.' }, 410);
    }
    if (existing.expires_at && new Date(String(existing.expires_at)).getTime() <= Date.now()) {
      return jsonResponse({ success: false, status: 'expired', message: 'This share link has expired.' }, 410);
    }
    if (existing.used_at) {
      return jsonResponse({ success: false, status: 'used', message: 'This one-time link has already been used.' }, 410);
    }

    return jsonResponse({ success: false, status: 'unavailable', message: 'Link cannot be consumed.' }, 400);
  } catch (err) {
    return jsonResponse(
      { success: false, message: err instanceof Error ? err.message : 'Failed to consume link.' },
      500,
    );
  }
});
