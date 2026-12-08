import { serve } from 'https://deno.land/std@0.168.0/http/server.ts';
import {
  corsHeaders,
  jsonResponse,
  requireAuthenticatedUser,
} from '../_shared/billing.ts';

const ALLOWED_CATEGORIES = new Set([
  'contact',
  'event_badge',
  'payment_upi',
  'wifi',
  'url',
  'product',
  'text',
]);

function toBase64Url(bytes: Uint8Array): string {
  const bin = Array.from(bytes, (b) => String.fromCharCode(b)).join('');
  return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

async function sha256Hex(input: string): Promise<string> {
  const data = new TextEncoder().encode(input);
  const hash = await crypto.subtle.digest('SHA-256', data);
  return Array.from(new Uint8Array(hash), (b) => b.toString(16).padStart(2, '0')).join('');
}

function computeExpiry(option: string): string | null {
  const now = Date.now();
  switch (option) {
    case '1h':
      return new Date(now + 1 * 60 * 60 * 1000).toISOString();
    case '24h':
      return new Date(now + 24 * 60 * 60 * 1000).toISOString();
    case '7d':
      return new Date(now + 7 * 24 * 60 * 60 * 1000).toISOString();
    case '30d':
      return new Date(now + 30 * 24 * 60 * 60 * 1000).toISOString();
    case 'never':
    default:
      return null;
  }
}

serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const { user, adminClient } = await requireAuthenticatedUser(req);
    const body = await req.json().catch(() => ({}));

    const category = String(body.category ?? '').trim().toLowerCase();
    const title = String(body.title ?? '').trim().slice(0, 160);
    const linkType = String(body.linkType ?? 'public').trim().toLowerCase();
    const expiryOption = String(body.expiryOption ?? '7d').trim().toLowerCase();
    const sharedData = body.sharedData;

    if (!ALLOWED_CATEGORIES.has(category)) {
      return jsonResponse({ success: false, message: 'Invalid QR category.' }, 400);
    }
    if (!title) {
      return jsonResponse({ success: false, message: 'Title is required.' }, 400);
    }
    if (linkType !== 'public' && linkType !== 'one_time') {
      return jsonResponse({ success: false, message: 'Invalid linkType.' }, 400);
    }
    if (!sharedData || typeof sharedData !== 'object' || Array.isArray(sharedData)) {
      return jsonResponse({ success: false, message: 'sharedData object is required.' }, 400);
    }

    const tokenBytes = new Uint8Array(32);
    crypto.getRandomValues(tokenBytes);
    const rawToken = toBase64Url(tokenBytes);
    const tokenHash = await sha256Hex(rawToken);
    const expiresAt = computeExpiry(expiryOption);

    const { data: inserted, error: insertErr } = await adminClient
      .from('qr_share_links')
      .insert({
        user_id: user.id,
        category,
        title,
        shared_data: sharedData,
        token_hash: tokenHash,
        link_type: linkType,
        expires_at: expiresAt,
      })
      .select('id, category, title, link_type, expires_at, created_at')
      .single();

    if (insertErr || !inserted) {
      return jsonResponse(
        { success: false, message: insertErr?.message ?? 'Failed to create share link.' },
        500,
      );
    }

    const baseUrl = (Deno.env.get('PUBLIC_SHARE_BASE_URL') ?? 'https://scanx.app/share').replace(/\/+$/, '');
    const shareUrl = `${baseUrl}/${rawToken}`;

    return jsonResponse({
      success: true,
      shareId: inserted.id,
      shareUrl,
      linkType: inserted.link_type,
      expiresAt: inserted.expires_at,
      createdAt: inserted.created_at,
    });
  } catch (err) {
    const msg = err instanceof Error ? err.message : 'Failed to create share link.';
    const status = msg.toLowerCase().includes('auth') || msg.toLowerCase().includes('token') ? 401 : 500;
    return jsonResponse({ success: false, message: msg }, status);
  }
});
