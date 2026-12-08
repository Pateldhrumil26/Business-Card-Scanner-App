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
    const url = new URL(req.url);
    let token = url.searchParams.get('token')?.trim() ?? '';
    if (!token && req.method === 'POST') {
      const body = await req.json().catch(() => ({}));
      token = String(body.token ?? '').trim();
    }

    if (!token || token.length < 16 || token.length > 256) {
      return jsonResponse({ success: false, status: 'invalid', message: 'Invalid share token.' }, 400);
    }

    const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
    const adminClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const tokenHash = await sha256Hex(token);
    const { data: row, error } = await adminClient
      .from('qr_share_links')
      .select('id, category, title, shared_data, link_type, expires_at, used_at, revoked_at, created_at')
      .eq('token_hash', tokenHash)
      .maybeSingle();

    if (error || !row) {
      return jsonResponse({ success: false, status: 'not_found', message: 'Share link not found.' }, 404);
    }

    if (row.revoked_at) {
      return jsonResponse(
        { success: false, status: 'revoked', message: 'This share link has been revoked by its owner.' },
        410,
      );
    }

    if (row.expires_at && new Date(String(row.expires_at)).getTime() <= Date.now()) {
      return jsonResponse(
        { success: false, status: 'expired', message: 'This share link has expired.' },
        410,
      );
    }

    if (row.link_type === 'one_time') {
      if (row.used_at) {
        return jsonResponse(
          { success: false, status: 'used', message: 'This one-time link has already been used.' },
          410,
        );
      }
      // Do NOT consume on preview/GET; require explicit View Details -> consume-qr-share
      return jsonResponse({
        success: true,
        status: 'pending_consume',
        requiresExplicitConsume: true,
        linkType: 'one_time',
        title: row.title,
        category: row.category,
        expiresAt: row.expires_at,
        createdAt: row.created_at,
      });
    }

    return jsonResponse({
      success: true,
      status: 'active',
      requiresExplicitConsume: false,
      linkType: row.link_type,
      title: row.title,
      category: row.category,
      sharedData: row.shared_data,
      expiresAt: row.expires_at,
      createdAt: row.created_at,
    });
  } catch (err) {
    return jsonResponse(
      { success: false, message: err instanceof Error ? err.message : 'Failed to load share link.' },
      500,
    );
  }
});
