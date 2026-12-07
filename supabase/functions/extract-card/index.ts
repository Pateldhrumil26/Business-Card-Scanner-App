import { serve } from 'https://deno.land/std@0.168.0/http/server.ts';
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import {
  extractWithGeminiOrFallback,
  mapGeminiContactsToLegacy,
} from './geminiExtractor.ts';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

const MAX_RAW_TEXT_CHARS = 15000;
const MAX_BATCH_CARDS = 25;
const BATCH_CONCURRENCY = 3;

async function verifyAuthenticatedUser(req: Request): Promise<string | null> {
  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const supabaseAnonKey = Deno.env.get('SUPABASE_ANON_KEY');
  if (!supabaseUrl || !supabaseAnonKey) {
    return 'local';
  }

  const authHeader = req.headers.get('Authorization') ?? '';
  if (!authHeader.startsWith('Bearer ')) {
    return null;
  }

  const client = createClient(supabaseUrl, supabaseAnonKey, {
    global: { headers: { Authorization: authHeader } },
  });
  const { data, error } = await client.auth.getUser();
  if (error || !data?.user) {
    return null;
  }
  return data.user.id;
}

serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const userId = await verifyAuthenticatedUser(req);
    if (!userId) {
      return new Response(
        JSON.stringify({ success: false, message: 'Unauthorized' }),
        {
          status: 401,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        },
      );
    }

    const body = await req.json();
    const userGeminiApiKey = typeof body.geminiApiKey === 'string' ? body.geminiApiKey.trim() : '';

    if (!userGeminiApiKey) {
      return new Response(
        JSON.stringify({
          success: false,
          message: 'Gemini API key is not configured. Please ask your Admin to add a Gemini API key.',
        }),
        {
          status: 400,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        },
      );
    }

    // Batch extraction mode: { cards: [{ index, rawText, lineData }] }
    if (Array.isArray(body.cards)) {
      const cards = body.cards.slice(0, MAX_BATCH_CARDS);
      const results: Array<Record<string, unknown>> = new Array(cards.length);

      for (let start = 0; start < cards.length; start += BATCH_CONCURRENCY) {
        const chunk = cards.slice(start, start + BATCH_CONCURRENCY);
        await Promise.all(
          chunk.map(async (card: any, offset: number) => {
            const pos = start + offset;
            const rawText = typeof card?.rawText === 'string'
              ? card.rawText.slice(0, MAX_RAW_TEXT_CHARS)
              : '';
            const lineData = Array.isArray(card?.lineData) ? card.lineData : undefined;
            const extraction = await extractWithGeminiOrFallback(rawText, lineData, userGeminiApiKey);
            const legacy = mapGeminiContactsToLegacy(extraction.contacts, rawText);

            results[pos] = {
              index: card?.index ?? pos,
              extractionMethod: extraction.extractionMethod,
              model: extraction.model,
              quotaExceeded: extraction.quotaExceeded,
              contacts: extraction.contacts,
              warnings: extraction.warnings,
              extracted: legacy,
            };
          }),
        );
      }

      return new Response(
        JSON.stringify({ success: true, data: results }),
        {
          status: 200,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        },
      );
    }

    // Single extraction mode: { rawText, lineData }
    const rawText = typeof body.rawText === 'string'
      ? body.rawText.slice(0, MAX_RAW_TEXT_CHARS)
      : '';
    const lineData = Array.isArray(body.lineData) ? body.lineData : undefined;
    const extraction = await extractWithGeminiOrFallback(rawText, lineData, userGeminiApiKey);
    const legacy = mapGeminiContactsToLegacy(extraction.contacts, rawText);

    return new Response(
      JSON.stringify({
        success: true,
        extractionMethod: extraction.extractionMethod,
        model: extraction.model,
        quotaExceeded: extraction.quotaExceeded,
        contacts: extraction.contacts,
        warnings: extraction.warnings,
        data: legacy,
      }),
      {
        status: 200,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      },
    );
  } catch (error) {
    return new Response(
      JSON.stringify({
        success: false,
        message: error instanceof Error ? error.message : 'Extraction failed',
      }),
      {
        status: 400,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      },
    );
  }
});
