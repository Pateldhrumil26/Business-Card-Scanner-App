import { serve } from 'https://deno.land/std@0.168.0/http/server.ts';
import {
  activateVerifiedPayment,
  corsHeaders,
  hmacSha256Hex,
  jsonResponse,
  requireAuthenticatedUser,
  timingSafeEqualHex,
} from '../_shared/billing.ts';

serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const { user, adminClient } = await requireAuthenticatedUser(req);
    const keyId = Deno.env.get('RAZORPAY_KEY_ID')?.trim() ?? '';
    const keySecret = Deno.env.get('RAZORPAY_KEY_SECRET')?.trim() ?? '';

    if (!keyId || !keySecret) {
      return jsonResponse({ success: false, message: 'Razorpay is not configured on server.' }, 500);
    }

    const body = await req.json();
    const orderId = String(body.razorpay_order_id ?? '').trim();
    const paymentId = String(body.razorpay_payment_id ?? '').trim();
    const signature = String(body.razorpay_signature ?? '').trim();

    if (!orderId || !paymentId || !signature) {
      return jsonResponse({ success: false, message: 'Missing Razorpay payment verification fields.' }, 400);
    }

    // 1. Verify HMAC-SHA256 signature
    const expectedSig = await hmacSha256Hex(keySecret, `${orderId}|${paymentId}`);
    if (!timingSafeEqualHex(expectedSig, signature.toLowerCase())) {
      return jsonResponse({ success: false, message: 'Invalid Razorpay payment signature.' }, 400);
    }

    // 2. Verify order belongs to the authenticated user
    const { data: paymentRow, error: payErr } = await adminClient
      .from('payments')
      .select('*')
      .eq('razorpay_order_id', orderId)
      .maybeSingle();

    if (payErr || !paymentRow) {
      return jsonResponse({ success: false, message: 'Payment order not found.' }, 404);
    }
    if (String(paymentRow.user_id) !== user.id) {
      return jsonResponse({ success: false, message: 'Forbidden: Order does not belong to current user.' }, 403);
    }

    // 3. Check actual payment status, order_id, amount & currency with Razorpay API
    const basicAuth = btoa(`${keyId}:${keySecret}`);
    const rzpRes = await fetch(`https://api.razorpay.com/v1/payments/${encodeURIComponent(paymentId)}`, {
      headers: { Authorization: `Basic ${basicAuth}` },
    });
    const rzpPayment = await rzpRes.json();

    if (!rzpRes.ok || !rzpPayment?.id) {
      return jsonResponse({ success: false, message: 'Could not verify payment with Razorpay.' }, 400);
    }

    const expectedPaise = Math.round(Number(paymentRow.amount) * 100);
    if (
      String(rzpPayment.order_id) !== orderId ||
      Number(rzpPayment.amount) !== expectedPaise ||
      String(rzpPayment.currency) !== String(paymentRow.currency ?? 'INR')
    ) {
      return jsonResponse({ success: false, message: 'Payment amount/currency/order mismatch.' }, 400);
    }

    const rzpStatus = String(rzpPayment.status ?? '').toLowerCase();
    if (rzpStatus !== 'captured' && rzpStatus !== 'authorized') {
      await adminClient
        .from('payments')
        .update({
          status: rzpStatus === 'failed' ? 'failed' : 'pending',
          razorpay_payment_id: paymentId,
          payment_method: String(rzpPayment.method ?? ''),
        })
        .eq('id', String(paymentRow.id));

      return jsonResponse(
        { success: false, message: `Payment status is "${rzpStatus}", not captured.` },
        400,
      );
    }

    const activated = await activateVerifiedPayment(adminClient, {
      paymentRow: paymentRow as Record<string, unknown>,
      razorpayPaymentId: paymentId,
      paymentMethod: String(rzpPayment.method ?? 'razorpay'),
      paidAtIso: new Date().toISOString(),
    });

    return jsonResponse({
      success: true,
      subscriptionId: activated.subscriptionId,
      expiryDate: activated.expiryDate,
    });
  } catch (err) {
    const msg = err instanceof Error ? err.message : 'Payment verification failed.';
    const status = msg.includes('token') || msg.includes('authorization') ? 401 : 400;
    return jsonResponse({ success: false, message: msg }, status);
  }
});
