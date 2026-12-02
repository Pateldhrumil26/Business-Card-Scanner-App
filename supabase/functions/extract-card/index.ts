import { serve } from 'https://deno.land/std@0.168.0/http/server.ts';
import CardParserService from './cardParser.ts';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const body = await req.json();

    // Batch extraction mode: { cards: [{ index, rawText, lineData }] }
    if (Array.isArray(body.cards)) {
      const results = body.cards.map((card: any, idx: number) => {
        const rawText = typeof card.rawText === 'string' ? card.rawText : '';
        const lineData = Array.isArray(card.lineData) ? card.lineData : undefined;
        const parsed = CardParserService.parse(rawText, lineData);
        return {
          index: card.index ?? idx,
          extracted: parsed,
        };
      });

      return new Response(
        JSON.stringify({ success: true, data: results }),
        {
          status: 200,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        },
      );
    }

    // Single extraction mode: { rawText, lineData }
    const rawText = typeof body.rawText === 'string' ? body.rawText : '';
    const lineData = Array.isArray(body.lineData) ? body.lineData : undefined;
    const parsed = CardParserService.parse(rawText, lineData);

    return new Response(
      JSON.stringify({ success: true, data: parsed }),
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
