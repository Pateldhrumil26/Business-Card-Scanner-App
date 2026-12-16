import { serve } from 'https://deno.land/std@0.168.0/http/server.ts';
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import {
  activateVerifiedPayment,
  corsHeaders,
  hmacSha256Hex,
  jsonResponse,
  syncUserEntitlements,
  timingSafeEqualHex,
} from '../_shared/billing.ts';

serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const webhookSecret = Deno.env.get('RAZORPAY_WEBHOOK_SECRET')?.trim() ?? '';
    const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';

    if (!webhookSecret || !supabaseUrl || !serviceRoleKey) {
      return jsonResponse({ success: false, message: 'Webhook server configuration error.' }, 500);
    }

    const rawBody = await req.text();
    const signature = (req.headers.get('x-razorpay-signature') ?? '').trim().toLowerCase();
    if (!signature) {
      return jsonResponse({ success: false, message: 'Missing webhook signature.' }, 401);
    }

    const expectedSig = await hmacSha256Hex(webhookSecret, rawBody);
    if (!timingSafeEqualHex(expectedSig, signature)) {
      return jsonResponse({ success: false, message: 'Invalid webhook signature.' }, 401);
    }

    const payload = JSON.parse(rawBody);
    const eventType = String(payload?.event ?? '');
    const paymentEntity = payload?.payload?.payment?.entity;
    const refundEntity = payload?.payload?.refund?.entity;
    const eventId =
      req.headers.get('x-razorpay-event-id') ??
      `${eventType}:${paymentEntity?.id ?? refundEntity?.id ?? payload?.created_at ?? rawBody.length}`;

    const adminClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    // Idempotency check
    const { data: existingEvent } = await adminClient
      .from('subscription_events')
      .select('id')
      .eq('event_id', eventId)
      .maybeSingle();

    if (existingEvent) {
      return jsonResponse({ success: true, duplicate: true });
    }

    let processingStatus = 'processed';

    if (eventType === 'payment.captured' && paymentEntity) {
      const orderId = String(paymentEntity.order_id ?? '');
      const paymentId = String(paymentEntity.id ?? '');
      const method = String(paymentEntity.method ?? 'razorpay');

      const { data: paymentRow } = await adminClient
        .from('payments')
        .select('*')
        .eq('razorpay_order_id', orderId)
        .maybeSingle();

      if (paymentRow) {
        await activateVerifiedPayment(adminClient, {
          paymentRow: paymentRow as Record<string, unknown>,
          razorpayPaymentId: paymentId,
          paymentMethod: method,
          paidAtIso: new Date().toISOString(),
        });
      } else {
        processingStatus = 'ignored_unknown_order';
      }
    } else if (eventType === 'payment.failed' && paymentEntity) {
      const orderId = String(paymentEntity.order_id ?? '');
      const paymentId = String(paymentEntity.id ?? '');
      const method = String(paymentEntity.method ?? '');

      await adminClient
        .from('payments')
        .update({
          status: 'failed',
          razorpay_payment_id: paymentId || null,
          payment_method: method,
        })
        .eq('razorpay_order_id', orderId)
        .neq('status', 'paid');
    } else if (eventType === 'refund.processed' && (refundEntity || paymentEntity)) {
      const paymentId = String(refundEntity?.payment_id ?? paymentEntity?.id ?? '');
      if (paymentId) {
        const { data: paymentRow } = await adminClient
          .from('payments')
          .select('id, user_id, subscription_id')
          .eq('razorpay_payment_id', paymentId)
          .maybeSingle();

        if (paymentRow) {
          await adminClient
            .from('payments')
            .update({ status: 'refunded' })
            .eq('id', String(paymentRow.id));

          if (paymentRow.subscription_id) {
            await adminClient
              .from('subscriptions')
              .update({ status: 'cancelled' })
              .eq('id', String(paymentRow.subscription_id));
          }

          await syncUserEntitlements(
            adminClient,
            String(paymentRow.user_id),
            [],
            {},
            null,
            'free',
          );
        }
      }
    } else {
      processingStatus = 'ignored_event';
    }

    await adminClient.from('subscription_events').insert({
      event_id: eventId,
      event_type: eventType,
      payload,
      processing_status: processingStatus,
    });

    return jsonResponse({ success: true, processingStatus });
  } catch (err) {
    return jsonResponse(
      { success: false, message: err instanceof Error ? err.message : 'Webhook processing failed.' },
      400,
    );
  }
});
