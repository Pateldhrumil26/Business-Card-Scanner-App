import CardParserService, { ILineData, IParsedCardData } from './cardParser.ts';

export interface IGeminiConfidence {
  overall: number;
  person_name: number;
  company_name: number;
  phone_numbers: number;
  email_addresses: number;
}

export interface IGeminiContact {
  person_name: string | null;
  designation: string | null;
  company_name: string | null;
  phone_numbers: string[];
  email_addresses: string[];
  website: string | null;
  address: string | null;
  city: string | null;
  state: string | null;
  country: string | null;
  pincode: string | null;
  gst_number: string | null;
  services: string[];
  social_links: string[];
  confidence: IGeminiConfidence;
}

export interface IGeminiExtractionResult {
  contacts: IGeminiContact[];
  warnings: string[];
  extractionMethod: 'gemini' | 'local_parser';
  model: string | null;
  quotaExceeded: boolean;
}

const GEMINI_MODEL = 'gemini-3.5-flash-lite';
const GEMINI_TIMEOUT_MS = 15000;
const MAX_RETRIES = 2;

const RESPONSE_SCHEMA = {
  type: 'OBJECT',
  properties: {
    contacts: {
      type: 'ARRAY',
      items: {
        type: 'OBJECT',
        properties: {
          person_name: { type: 'STRING', nullable: true },
          designation: { type: 'STRING', nullable: true },
          company_name: { type: 'STRING', nullable: true },
          phone_numbers: { type: 'ARRAY', items: { type: 'STRING' } },
          email_addresses: { type: 'ARRAY', items: { type: 'STRING' } },
          website: { type: 'STRING', nullable: true },
          address: { type: 'STRING', nullable: true },
          city: { type: 'STRING', nullable: true },
          state: { type: 'STRING', nullable: true },
          country: { type: 'STRING', nullable: true },
          pincode: { type: 'STRING', nullable: true },
          gst_number: { type: 'STRING', nullable: true },
          services: { type: 'ARRAY', items: { type: 'STRING' } },
          social_links: { type: 'ARRAY', items: { type: 'STRING' } },
          confidence: {
            type: 'OBJECT',
            properties: {
              overall: { type: 'NUMBER' },
              person_name: { type: 'NUMBER' },
              company_name: { type: 'NUMBER' },
              phone_numbers: { type: 'NUMBER' },
              email_addresses: { type: 'NUMBER' },
            },
            required: [
              'overall',
              'person_name',
              'company_name',
              'phone_numbers',
              'email_addresses',
            ],
          },
        },
        required: [
          'person_name',
          'designation',
          'company_name',
          'phone_numbers',
          'email_addresses',
          'website',
          'address',
          'city',
          'state',
          'country',
          'pincode',
          'gst_number',
          'services',
          'social_links',
          'confidence',
        ],
      },
    },
    warnings: { type: 'ARRAY', items: { type: 'STRING' } },
  },
  required: ['contacts', 'warnings'],
};

function cleanNullableString(val: unknown): string | null {
  if (val === null || val === undefined) return null;
  const s = String(val).trim();
  if (!s || s.toLowerCase() === 'null' || s.toLowerCase() === 'n/a') return null;
  return s;
}

function cleanStringArray(val: unknown): string[] {
  if (!Array.isArray(val)) return [];
  const seen = new Set<string>();
  const out: string[] = [];
  for (const item of val) {
    const s = cleanNullableString(item);
    if (s && !seen.has(s)) {
      seen.add(s);
      out.push(s);
    }
  }
  return out;
}

function clampConfidence(val: unknown, fallback = 0): number {
  const num = typeof val === 'number' ? val : Number(val);
  if (!Number.isFinite(num)) return fallback;
  return Math.max(0, Math.min(1, Math.round(num * 100) / 100));
}

function sanitizeContact(raw: Record<string, unknown>, rawText: string): IGeminiContact {
  const phones = cleanStringArray(raw.phone_numbers);
  const emails = cleanStringArray(raw.email_addresses).map((e) => e.toLowerCase());
  const gstRaw = cleanNullableString(raw.gst_number);
  const gst = gstRaw ? gstRaw.toUpperCase().replace(/\s+/g, '') : null;

  // Validate GSTIN format if present; avoid accepting hallucinated strings
  const validGst =
    gst && /^\d{2}[A-Z]{5}\d{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}$/.test(gst)
      ? gst
      : null;

  const confRaw =
    raw.confidence && typeof raw.confidence === 'object'
      ? (raw.confidence as Record<string, unknown>)
      : {};

  const personName = cleanNullableString(raw.person_name);
  const companyName = cleanNullableString(raw.company_name);

  const hasText = rawText.trim().length > 0;
  const personConf = clampConfidence(confRaw.person_name, personName ? 0.75 : 0.0);
  const companyConf = clampConfidence(confRaw.company_name, companyName ? 0.75 : 0.0);
  const phoneConf = clampConfidence(confRaw.phone_numbers, phones.length > 0 ? 0.85 : 0.0);
  const emailConf = clampConfidence(confRaw.email_addresses, emails.length > 0 ? 0.85 : 0.0);
  const overallConf = clampConfidence(
    confRaw.overall,
    hasText ? (personConf + companyConf + phoneConf + emailConf) / 4 : 0.0,
  );

  return {
    person_name: personName,
    designation: cleanNullableString(raw.designation),
    company_name: companyName,
    phone_numbers: phones,
    email_addresses: emails,
    website: cleanNullableString(raw.website),
    address: cleanNullableString(raw.address),
    city: cleanNullableString(raw.city),
    state: cleanNullableString(raw.state),
    country: cleanNullableString(raw.country),
    pincode: cleanNullableString(raw.pincode),
    gst_number: validGst,
    services: cleanStringArray(raw.services),
    social_links: cleanStringArray(raw.social_links),
    confidence: {
      overall: overallConf,
      person_name: personConf,
      company_name: companyConf,
      phone_numbers: phoneConf,
      email_addresses: emailConf,
    },
  };
}

export function mapLocalParserToGemini(parsed: IParsedCardData): IGeminiContact[] {
  const basePhones = [parsed.phone, parsed.alternativePhone]
    .map((p) => p.trim())
    .filter((p) => p.length > 0);
  const baseEmails = parsed.email.trim() ? [parsed.email.trim().toLowerCase()] : [];
  const services = parsed.servicesOffered
    ? parsed.servicesOffered
        .split(/[,;\n]+/)
        .map((s) => s.trim())
        .filter((s) => s.length > 0)
    : [];

  const confScore = Math.max(0, Math.min(1, (parsed.confidenceScore || 50) / 100));

  if (parsed.detectedPersons && parsed.detectedPersons.length >= 2) {
    return parsed.detectedPersons.map((p) => ({
      person_name: p.name.trim() || null,
      designation: p.designation.trim() || parsed.designation.trim() || null,
      company_name: parsed.companyName.trim() || null,
      phone_numbers: p.phone.trim() ? [p.phone.trim(), ...basePhones.filter((b) => b !== p.phone.trim())] : basePhones,
      email_addresses: p.email.trim() ? [p.email.trim().toLowerCase()] : baseEmails,
      website: parsed.website.trim() || null,
      address: parsed.address.trim() || null,
      city: parsed.city.trim() || null,
      state: parsed.state.trim() || null,
      country: parsed.country.trim() || null,
      pincode: null,
      gst_number: parsed.gstNumber.trim() || null,
      services,
      social_links: [],
      confidence: {
        overall: confScore,
        person_name: p.name.trim() ? confScore : 0,
        company_name: parsed.companyName.trim() ? confScore : 0,
        phone_numbers: basePhones.length > 0 ? 0.85 : 0,
        email_addresses: baseEmails.length > 0 ? 0.9 : 0,
      },
    }));
  }

  return [
    {
      person_name: parsed.personName.trim() || null,
      designation: parsed.designation.trim() || null,
      company_name: parsed.companyName.trim() || null,
      phone_numbers: basePhones,
      email_addresses: baseEmails,
      website: parsed.website.trim() || null,
      address: parsed.address.trim() || null,
      city: parsed.city.trim() || null,
      state: parsed.state.trim() || null,
      country: parsed.country.trim() || null,
      pincode: null,
      gst_number: parsed.gstNumber.trim() || null,
      services,
      social_links: [],
      confidence: {
        overall: confScore,
        person_name: parsed.personName.trim() ? confScore : 0,
        company_name: parsed.companyName.trim() ? confScore : 0,
        phone_numbers: basePhones.length > 0 ? 0.85 : 0,
        email_addresses: baseEmails.length > 0 ? 0.9 : 0,
      },
    },
  ];
}

export function mapGeminiContactsToLegacy(
  contacts: IGeminiContact[],
  rawText: string,
): IParsedCardData {
  const primary = contacts[0];
  if (!primary) {
    return CardParserService.parseBusinessCardText(rawText);
  }

  const missingFields: string[] = [];
  if (!primary.person_name) missingFields.push('personName');
  if (!primary.company_name) missingFields.push('companyName');
  if (primary.phone_numbers.length === 0) missingFields.push('phone');
  if (primary.email_addresses.length === 0) missingFields.push('email');
  if (!primary.address) missingFields.push('address');

  return {
    personName: primary.person_name ?? '',
    companyName: primary.company_name ?? '',
    designation: primary.designation ?? '',
    phone: primary.phone_numbers[0] ?? '',
    alternativePhone: primary.phone_numbers[1] ?? '',
    email: primary.email_addresses[0] ?? '',
    website: primary.website ?? '',
    address: [primary.address, primary.pincode].filter(Boolean).join(' - '),
    city: primary.city ?? '',
    state: primary.state ?? '',
    country: primary.country ?? 'India',
    gstNumber: primary.gst_number ?? '',
    category: 'Business',
    servicesOffered: primary.services.join(', '),
    confidenceScore: Math.round((primary.confidence.overall || 0) * 100),
    missingFields,
    hasMultiplePersons: contacts.length >= 2,
    detectedPersons: contacts.map((c) => ({
      name: c.person_name ?? '',
      designation: c.designation ?? '',
      phone: c.phone_numbers[0] ?? '',
      email: c.email_addresses[0] ?? '',
    })),
  };
}

function buildPrompt(rawText: string, lineData?: ILineData[]): string {
  const lineSummary =
    lineData && lineData.length > 0
      ? lineData
          .slice(0, 80)
          .map(
            (l) =>
              `- "${l.text}" (h=${Math.round(l.height)}, top=${Math.round(l.top)}, left=${Math.round(l.left)})`,
          )
          .join('\n')
      : 'Not available';

  return `You are an expert business card information extractor.
Analyze the Google ML Kit OCR text (which may include Front and Back side of a card, in English or mixed Indian/international formats) and return accurate structured JSON.

Rules:
1. Distinguish company_name (organizations, Enterprise, Pvt Ltd, LLP, Solutions, Works, Shop, Clinic, etc.) separately from person_name.
2. If multiple people appear on the card, return multiple objects in "contacts" (sharing company/address if applicable, while keeping individual phones/emails/designations separate).
3. Extract ALL phone numbers (Indian mobile +91/10-digit, landline, international) into phone_numbers, and ALL emails into email_addresses.
4. Extract 15-character Indian GSTIN into gst_number if present.
5. Extract postal/PIN code into pincode, and LinkedIn/Instagram/social URLs into social_links.
6. NEVER invent or guess missing information. Return null for unavailable scalar fields and [] for unavailable arrays.
7. Score confidence between 0.0 and 1.0 honestly based on OCR clarity and ambiguity. Add a short string to "warnings" if text is noisy, ambiguous, or missing key fields.

OCR Raw Text:
"""
${rawText}
"""

OCR Line Layout Hints (height indicates font prominence):
${lineSummary}`;
}

async function sleep(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

export async function extractWithGeminiOrFallback(
  rawText: string,
  lineData?: ILineData[],
  apiKeyOverride?: string,
): Promise<IGeminiExtractionResult> {
  const trimmed = rawText.trim();
  if (!trimmed) {
    return {
      contacts: [],
      warnings: ['No OCR text provided.'],
      extractionMethod: 'local_parser',
      model: null,
      quotaExceeded: false,
    };
  }

  const apiKey = (apiKeyOverride ?? '').trim() || Deno.env.get('GEMINI_API_KEY')?.trim();
  if (!apiKey) {
    const localParsed = CardParserService.parseBusinessCardText(rawText, lineData);
    return {
      contacts: mapLocalParserToGemini(localParsed),
      warnings: ['AI extraction not configured; used local parser fallback.'],
      extractionMethod: 'local_parser',
      model: null,
      quotaExceeded: false,
    };
  }

  const url = `https://generativelanguage.googleapis.com/v1beta/models/${GEMINI_MODEL}:generateContent?key=${encodeURIComponent(apiKey)}`;
  const requestBody = JSON.stringify({
    contents: [
      {
        role: 'user',
        parts: [{ text: buildPrompt(rawText, lineData) }],
      },
    ],
    generationConfig: {
      temperature: 0.1,
      responseMimeType: 'application/json',
      responseSchema: RESPONSE_SCHEMA,
    },
  });

  let quotaExceeded = false;
  let lastError = 'Gemini extraction failed';

  for (let attempt = 0; attempt <= MAX_RETRIES; attempt++) {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), GEMINI_TIMEOUT_MS);

    try {
      const resp = await fetch(url, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: requestBody,
        signal: controller.signal,
      });
      clearTimeout(timer);

      if (resp.status === 429) {
        quotaExceeded = true;
        lastError = 'Gemini API quota exceeded';
        if (attempt < MAX_RETRIES) {
          await sleep(450 * (attempt + 1));
          continue;
        }
        break;
      }

      if (resp.status >= 500) {
        lastError = `Gemini server error (${resp.status})`;
        if (attempt < MAX_RETRIES) {
          await sleep(400 * (attempt + 1));
          continue;
        }
        break;
      }

      if (!resp.ok) {
        lastError = `Gemini request failed (${resp.status})`;
        break;
      }

      const json = await resp.json();
      const textOut = json?.candidates?.[0]?.content?.parts?.[0]?.text;
      if (typeof textOut !== 'string' || !textOut.trim()) {
        lastError = 'Empty Gemini response';
        if (attempt < MAX_RETRIES) {
          await sleep(350);
          continue;
        }
        break;
      }

      const parsedJson = JSON.parse(textOut);
      const rawContacts = Array.isArray(parsedJson?.contacts) ? parsedJson.contacts : [];
      const warnings = cleanStringArray(parsedJson?.warnings);

      if (rawContacts.length === 0) {
        lastError = 'Gemini returned no contacts';
        break;
      }

      const sanitizedContacts = rawContacts
        .filter((c: unknown): c is Record<string, unknown> => Boolean(c && typeof c === 'object'))
        .map((c: Record<string, unknown>) => sanitizeContact(c, rawText));

      if (sanitizedContacts.length === 0) {
        lastError = 'Invalid contact structure from Gemini';
        break;
      }

      return {
        contacts: sanitizedContacts,
        warnings,
        extractionMethod: 'gemini',
        model: GEMINI_MODEL,
        quotaExceeded: false,
      };
    } catch (err) {
      clearTimeout(timer);
      const msg = err instanceof Error ? err.message : String(err);
      lastError = msg.includes('AbortError') ? 'Gemini request timed out' : msg;
      if (attempt < MAX_RETRIES) {
        await sleep(400 * (attempt + 1));
        continue;
      }
    }
  }

  // Graceful fallback to local parser
  const localParsed = CardParserService.parseBusinessCardText(rawText, lineData);
  const fallbackWarning = quotaExceeded
    ? 'AI quota exceeded — extracted using offline local parser.'
    : `AI unavailable (${lastError}) — extracted using local parser.`;

  return {
    contacts: mapLocalParserToGemini(localParsed),
    warnings: [fallbackWarning],
    extractionMethod: 'local_parser',
    model: null,
    quotaExceeded,
  };
}
