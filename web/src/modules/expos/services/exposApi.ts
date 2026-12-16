/*  */import { supabase } from '../../../shared/lib/supabase';
import { ExpoRecord, ExpoSource } from '../types';

export function normalizeUrl(raw: string): string {
  const t = raw.trim();
  if (!t) return '';
  if (t.startsWith('http://') || t.startsWith('https://')) return t;
  return `https://${t}`;
}

function extractDomain(url: string): string {
  try {
    return new URL(normalizeUrl(url)).hostname.replace(/^www\./, '').toLowerCase();
  } catch {
    return '';
  }
}

const MONTH_MAP: Record<string, number> = {
  jan: 1, january: 1,
  feb: 2, february: 2,
  mar: 3, march: 3,
  apr: 4, april: 4,
  may: 5,
  jun: 6, june: 6,
  jul: 7, july: 7,
  aug: 8, august: 8,
  sep: 9, sept: 9, september: 9,
  oct: 10, october: 10,
  nov: 11, november: 11,
  dec: 12, december: 12,
};

function pad2(n: number): string {
  return String(n).padStart(2, '0');
}

function makeIsoDate(year: number, month: number, day: number): string | null {
  if (year < 2020 || year > 2035 || month < 1 || month > 12 || day < 1 || day > 31) {
    return null;
  }
  const d = new Date(Date.UTC(year, month - 1, day));
  if (
    d.getUTCFullYear() !== year ||
    d.getUTCMonth() !== month - 1 ||
    d.getUTCDate() !== day
  ) {
    return null;
  }
  return `${year}-${pad2(month)}-${pad2(day)}`;
}

function decodeHtml(str: string): string {
  return str
    .replace(/&#038;|&amp;/gi, '&')
    .replace(/&#8211;|&ndash;/gi, '–')
    .replace(/&#8212;|&mdash;/gi, '—')
    .replace(/&#39;|&#039;|&apos;/gi, "'")
    .replace(/&quot;/gi, '"')
    .replace(/&lt;/gi, '<')
    .replace(/&gt;/gi, '>')
    .replace(/&nbsp;/gi, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

function toIsoDate(value: unknown): string | null {
  if (typeof value !== 'string' || !value.trim()) return null;
  const s = value.trim();
  // Convert explicit UTC timestamps to Asia/Kolkata (+05:30) so midnight IST never shifts back 1 day.
  if (/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(?::\d{2})?(?:\.\d+)?(?:Z|\+00:00)$/i.test(s)) {
    const dt = new Date(s);
    if (!Number.isNaN(dt.getTime())) {
      const ist = new Date(dt.getTime() + 330 * 60 * 1000);
      return makeIsoDate(ist.getUTCFullYear(), ist.getUTCMonth() + 1, ist.getUTCDate());
    }
  }
  // Keep YYYY-MM-DD (including local/offset timestamps like +05:30) untouched.
  const m = s.match(/^(\d{4})-(\d{2})-(\d{2})/);
  if (m) return makeIsoDate(Number(m[1]), Number(m[2]), Number(m[3]));

  const dmy = s.match(
    /\b(\d{1,2})(?:st|nd|rd|th)?\s+(Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|Jun(?:e)?|Jul(?:y)?|Aug(?:ust)?|Sep(?:t(?:ember)?)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)\s*,?\s*(202\d|203\d)\b/i,
  );
  if (dmy) {
    const mon = MONTH_MAP[dmy[2].toLowerCase()];
    if (mon) return makeIsoDate(Number(dmy[3]), mon, Number(dmy[1]));
  }
  const mdy = s.match(
    /\b(Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|Jun(?:e)?|Jul(?:y)?|Aug(?:ust)?|Sep(?:t(?:ember)?)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)\s+(\d{1,2})(?:st|nd|rd|th)?\s*,?\s*(202\d|203\d)\b/i,
  );
  if (mdy) {
    const mon = MONTH_MAP[mdy[1].toLowerCase()];
    if (mon) return makeIsoDate(Number(mdy[3]), mon, Number(mdy[2]));
  }

  const d = new Date(s);
  if (Number.isNaN(d.getTime())) return null;
  return makeIsoDate(d.getFullYear(), d.getMonth() + 1, d.getDate());
}

function extractDateRangeFromText(
  rawText: string,
  fallbackYear: number,
  cutoffIso: string | null,
): { start: string; end: string; score: number } | null {
  const text = decodeHtml(rawText);
  const candidates: Array<{ start: string; end: string; score: number }> = [];

  const addCandidate = (start: string | null, end: string | null, score: number) => {
    if (!start || !end || end < start) return;
    if (cutoffIso && end < cutoffIso) return;
    candidates.push({ start, end, score });
  };

  // 1. Cross-month range: "29 Jan - 2 Feb 2027"
  const crossMonth =
    /\b(\d{1,2})(?:st|nd|rd|th)?\s+(Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|Jun(?:e)?|Jul(?:y)?|Aug(?:ust)?|Sep(?:t(?:ember)?)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)(?:\s*,?\s*(202\d|203\d))?\s*(?:[-–—|]|to)\s*(\d{1,2})(?:st|nd|rd|th)?\s+(Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|Jun(?:e)?|Jul(?:y)?|Aug(?:ust)?|Sep(?:t(?:ember)?)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)\s*,?\s*(202\d|203\d)?\b/gi;
  for (const m of text.matchAll(crossMonth)) {
    const y2 = Number(m[6] || m[3] || fallbackYear);
    const y1 = Number(m[3] || y2);
    const mon1 = MONTH_MAP[m[2].toLowerCase()];
    const mon2 = MONTH_MAP[m[5].toLowerCase()];
    if (!y1 || !y2 || !mon1 || !mon2) continue;
    addCandidate(
      makeIsoDate(y1, mon1, Number(m[1])),
      makeIsoDate(y2, mon2, Number(m[4])),
      m[6] ? 10 : 7,
    );
  }

  // 2. Same-month multi-day list: "19–21 December 2026", "20-21-22 FEB 2027", "20, 21, 22, 23, 24 August 2026"
  const sameMonthDmy =
    /\b(\d{1,2}(?:st|nd|rd|th)?(?:\s*(?:[-–—|,&]|to)\s*\d{1,2}(?:st|nd|rd|th)?)+)\s+(Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|Jun(?:e)?|Jul(?:y)?|Aug(?:ust)?|Sep(?:t(?:ember)?)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)(?:\s*,?\s*(202\d|203\d))?\b/gi;
  for (const m of text.matchAll(sameMonthDmy)) {
    const nums = [...m[1].matchAll(/\d{1,2}/g)]
      .map((x) => Number(x[0]))
      .filter((n) => n >= 1 && n <= 31);
    const mon = MONTH_MAP[m[2].toLowerCase()];
    const yr = Number(m[3] || fallbackYear);
    if (nums.length >= 2 && mon && yr) {
      const startDay = nums[0];
      const endDay = nums[nums.length - 1];
      if (endDay >= startDay && endDay - startDay <= 15) {
        addCandidate(
          makeIsoDate(yr, mon, startDay),
          makeIsoDate(yr, mon, endDay),
          m[3] ? 10 : 6,
        );
      }
    }
  }

  // 3. Month-first multi-day: "JAN 21 22 23 24 25", "February 20-24, 2027"
  const monthFirstMulti =
    /\b(Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|Jun(?:e)?|Jul(?:y)?|Aug(?:ust)?|Sep(?:t(?:ember)?)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)\s+(\d{1,2}(?:st|nd|rd|th)?(?:\s*(?:[-–—|,&]|to|\s)\s*\d{1,2}(?:st|nd|rd|th)?(?!:))+)(?:\s*,?\s*(202\d|203\d))?\b/gi;
  for (const m of text.matchAll(monthFirstMulti)) {
    const nums = [...m[2].matchAll(/\d{1,2}/g)]
      .map((x) => Number(x[0]))
      .filter((n) => n >= 1 && n <= 31);
    const mon = MONTH_MAP[m[1].toLowerCase()];
    const yr = Number(m[3] || fallbackYear);
    if (nums.length >= 2 && mon && yr) {
      const startDay = nums[0];
      const endDay = nums[nums.length - 1];
      if (endDay >= startDay && endDay - startDay <= 10) {
        addCandidate(
          makeIsoDate(yr, mon, startDay),
          makeIsoDate(yr, mon, endDay),
          m[3] ? 10 : 6,
        );
      }
    }
  }

  // 4. Two adjacent single dates (e.g., "22 Nov 2027 ... 26 Nov 2027")
  const singleDates: Array<{ iso: string; index: number }> = [];
  const singleRe =
    /\b(\d{1,2})(?:st|nd|rd|th)?\s+(Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|Jun(?:e)?|Jul(?:y)?|Aug(?:ust)?|Sep(?:t(?:ember)?)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)\s*,?\s*(202\d|203\d)\b/gi;
  for (const m of text.matchAll(singleRe)) {
    const mon = MONTH_MAP[m[2].toLowerCase()];
    const iso = mon ? makeIsoDate(Number(m[3]), mon, Number(m[1])) : null;
    if (iso) singleDates.push({ iso, index: m.index ?? 0 });
  }
  for (let i = 0; i < singleDates.length - 1; i++) {
    const a = singleDates[i];
    const b = singleDates[i + 1];
    if (b.index - a.index <= 120 && b.iso >= a.iso) {
      const diffDays = (Date.parse(b.iso) - Date.parse(a.iso)) / 86400000;
      if (diffDays <= 14) addCandidate(a.iso, b.iso, 8);
    }
  }
  if (singleDates.length > 0) {
    addCandidate(singleDates[0].iso, singleDates[0].iso, 3);
  }

  candidates.sort((a, b) => b.score - a.score);
  return candidates[0] ?? null;
}

function extractPrimaryDatesFromHtml(
  html: string,
  cutoffIso: string | null,
): { start: string; end: string; title: string; description: string; pageYear: number | null } | null {
  const titleRaw = (html.match(/<title[^>]*>([\s\S]*?)<\/title>/i) || [])[1] || '';
  const ogTitleRaw =
    (html.match(/<meta[^>]+property=["']og:title["'][^>]+content=["']([^"']+)["']/i) ||
      html.match(/<meta[^>]+content=["']([^"']+)["'][^>]+property=["']og:title["']/i) ||
      [])[1] || '';
  const metaDescRaw =
    (html.match(/<meta[^>]+name=["']description["'][^>]+content=["']([^"']+)["']/i) ||
      html.match(/<meta[^>]+property=["']og:description["'][^>]+content=["']([^"']+)["']/i) ||
      [])[1] || '';
  const h1Raw = ((html.match(/<h1[^>]*>([\s\S]*?)<\/h1>/i) || [])[1] || '').replace(/<[^>]+>/g, ' ');

  const title = decodeHtml(ogTitleRaw || titleRaw || h1Raw).split('|')[0].trim();
  const description = decodeHtml(metaDescRaw);
  const hintText = `${titleRaw} ${ogTitleRaw} ${metaDescRaw} ${h1Raw}`;

  const yearMatch =
    hintText.match(/\b(202[5-9]|203\d)\b/) ||
    html.match(/targetDate\s*=\s*new\s+Date\(['"](202[5-9]|203\d)-/i) ||
    html.match(/data-date=["'][^"']*\b(202[5-9]|203\d)\b/i) ||
    html.match(/\b(202[5-9]|203\d)\b/);
  const fallbackYear = yearMatch ? Number(yearMatch[1]) : new Date().getFullYear();

  const headerRange = extractDateRangeFromText(`${titleRaw} ${ogTitleRaw} ${metaDescRaw}`, fallbackYear, cutoffIso);
  if (headerRange) {
    return { ...headerRange, title, description, pageYear: yearMatch ? Number(yearMatch[1]) : null };
  }

  const visibleText = html
    .replace(/<script[\s\S]*?<\/script>/gi, ' ')
    .replace(/<style[\s\S]*?<\/style>/gi, ' ')
    .replace(/<noscript[\s\S]*?<\/noscript>/gi, ' ')
    .replace(/<!--[\s\S]*?-->/g, ' ')
    .replace(/<[^>]+>/g, ' ')
    .replace(/\s+/g, ' ')
    .slice(0, 20000);

  const bodyRange = extractDateRangeFromText(visibleText, fallbackYear, cutoffIso);
  if (bodyRange) {
    return { ...bodyRange, title, description, pageYear: yearMatch ? Number(yearMatch[1]) : null };
  }

  return null;
}

function isDirectoryListingUrl(url: string): boolean {
  const lower = url.toLowerCase();
  return (
    lower.includes('eventbrite.') ||
    lower.includes('allevents.') ||
    lower.includes('indiaexpomart.com/events') ||
    /^https?:\/\/(?:www\.)?sgcci\.in\/?$/.test(lower)
  );
}

function classifyIndustry(text: string): string {
  const lower = text.toLowerCase();
  const rules: Array<[string, string[]]> = [
    ['LED & Lighting', ['led ', 'led expo', 'lighting', 'luminaire', 'illumination', 'lamp', 'light india']],
    ['Manufacturing & Engineering', ['machinery', 'engineering', 'manufacturing', 'plast', 'polymer', 'rubber', 'cement', 'print', 'pack', 'corrupack', 'boiler', 'metal', 'steel', 'foundry', 'tool', 'engi', 'imtex', 'himtex', 'd2c', 'msme', 'chemical', 'chemtech', 'glass', 'hardware', 'wood']],
    ['Textiles & Apparel', ['textile', 'garment', 'apparel', 'fabric', 'yarn', 'weaving', 'sitex', 'fashion', 'leather', 'footwear', 'handloom']],
    ['Healthcare & Pharma', ['pharma', 'medical', 'medtech', 'healthcare', 'hospital', 'biotech', 'dental', 'cphi', 'endo', 'med expo', 'diagnostic', 'surgical', 'lab ']],
    ['Food & Hospitality', ['food', 'indusfood', 'hospitality', 'bakery', 'dairy', 'beverage', 'aahar', 'agri', 'agriculture', 'hotel', 'horeca', 'organic']],
    ['Energy & Electrical', ['solar', 'power', 'electrical', 'energy', 'battery', 'elecrama', 'renewable', 'switchgear', 'cable', 'wire', 'waste 2 wealth', 'waste2wealth']],
    ['Automotive & Mobility', ['automotive', 'automobile', 'auto expo', 'ev expo', 'electric vehicle', 'tyre', 'logistics', 'warehouse', 'supply chain', 'transport']],
    ['Finance & Fintech', ['finance', 'fintech', 'trading', 'investment', 'finbridge', 'banking', 'insurance']],
    ['Technology & AI', ['software', 'cyber', 'cloud', 'electronics', 'semiconductor', 'startup', 'tech', 'ai ', 'iot', 'telecom', 'digital', 'saas', 'convergence']],
    ['Industrial Automation', ['automation', 'robotics', 'cnc', 'laser', 'metrology', 'pneumatic', 'hydraulic', 'instrumentation']],
    ['Construction & Real Estate', ['construction', 'building', 'ceramic', 'architecture', 'infra', 'infrastructure', 'design show', 'interior', 'furniture', 'real estate']],
  ];
  for (const [ind, words] of rules) {
    if (words.some((w) => lower.includes(w))) return ind;
  }
  return 'General Business';
}

const NON_B2B_FILTER = /bhakti|hyrox|marathon|concert|music fest|santopia|religious/i;

// Cached per session so missing optional `expo_sources` table never causes repeated 404 requests
let expoSourcesSupported: boolean | null = null;
let edgeSyncAvailable: boolean | null = null;
const LOCAL_SOURCES_KEY = 'scanx_admin_custom_expo_sources';

function readLocalExtraSources(): ExpoSource[] {
  try {
    const raw = localStorage.getItem(LOCAL_SOURCES_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? (parsed as ExpoSource[]) : [];
  } catch {
    return [];
  }
}

function saveLocalExtraSource(source: ExpoSource): void {
  const list = readLocalExtraSources().filter(
    (s) => extractDomain(s.url) !== extractDomain(source.url),
  );
  list.unshift(source);
  localStorage.setItem(LOCAL_SOURCES_KEY, JSON.stringify(list));
}

function removeLocalExtraSource(url: string): void {
  const dom = extractDomain(url);
  const list = readLocalExtraSources().filter((s) => extractDomain(s.url) !== dom);
  localStorage.setItem(LOCAL_SOURCES_KEY, JSON.stringify(list));
}

function formatFriendlyFetchError(rawError: string): string {
  const err = rawError.trim();
  if (/HTTP\s*403|cloudflare|just a moment|blocked/i.test(err)) {
    return 'Blocked by website Cloudflare / anti-bot security (HTTP 403). Automated scraping is blocked by this domain — use official expo URLs or Eventbrite / India Expo Mart / HITEX, or add the expo manually in Live India Expos.';
  }
  return err || 'Could not reach website.';
}

async function fetchWebsiteHtmlFromAdminServer(targetUrl: string): Promise<{
  ok: boolean;
  html: string;
  error: string;
}> {
  try {
    const resp = await fetch(`/__expo_fetch?url=${encodeURIComponent(targetUrl)}`, {
      signal: AbortSignal.timeout(14000),
    });
    if (resp.ok && resp.headers.get('content-type')?.includes('application/json')) {
      const payload = (await resp.json()) as { ok?: boolean; html?: string; error?: string };
      return {
        ok: Boolean(payload.ok),
        html: payload.html ?? '',
        error: payload.ok ? '' : formatFriendlyFetchError(payload.error ?? ''),
      };
    }
  } catch {
    // Not running under Vite server
  }
  return { ok: false, html: '', error: 'Website fetcher unavailable' };
}

/**
 * Resolves smart India-specific event listing URLs when an admin enters a broad
 * directory homepage (like eventbrite.com or allevents.in).
 */
function buildCandidateUrls(inputUrl: string, city: string): string[] {
  const clean = normalizeUrl(inputUrl);
  const urls: string[] = [clean];
  try {
    const u = new URL(clean);
    const host = u.hostname.replace(/^www\./, '').toLowerCase();
    const isRoot = u.pathname === '/' || u.pathname === '';

    if (host.includes('eventbrite.') && isRoot) {
      if (city.trim()) {
        const slug = city.trim().toLowerCase().replace(/\s+/g, '-');
        urls.unshift(`https://www.eventbrite.com/d/india--${slug}/business--events/`);
      }
      urls.unshift('https://www.eventbrite.com/d/india/business--events/');
    } else if (host.includes('allevents.in') && isRoot) {
      const slug = city.trim()
        ? city.trim().toLowerCase().replace(/\s+/g, '-')
        : 'ahmedabad';
      urls.unshift(`https://allevents.in/${slug}/business`);
    }
  } catch {
    // Ignore parse error
  }
  return [...new Set(urls)];
}

function flattenJsonLdCandidates(parsed: unknown): Array<Record<string, unknown>> {
  const out: Array<Record<string, unknown>> = [];
  const visit = (node: unknown) => {
    if (!node) return;
    if (Array.isArray(node)) {
      for (const x of node) visit(x);
      return;
    }
    if (typeof node !== 'object') return;
    const obj = node as Record<string, unknown>;
    if (Array.isArray(obj['@graph'])) visit(obj['@graph']);
    if (Array.isArray(obj.itemListElement)) {
      for (const el of obj.itemListElement) {
        if (el && typeof el === 'object' && 'item' in (el as Record<string, unknown>)) {
          visit((el as Record<string, unknown>).item);
        } else {
          visit(el);
        }
      }
    }
    out.push(obj);
  };
  visit(parsed);
  return out;
}

function extractPageMetaAndEvents(
  html: string,
  pageUrl: string,
  defaults: {
    city: string;
    state: string;
    isActive: boolean;
    sourceId: string | null;
  },
) {
  const abs = (u: string) => {
    try {
      return new URL(u.replace(/&amp;/g, '&'), pageUrl).href;
    } catch {
      return '';
    }
  };

  const ogImgRaw =
    (html.match(/<meta[^>]+property=["']og:image["'][^>]+content=["']([^"']+)["']/i) ||
      html.match(/<meta[^>]+content=["']([^"']+)["'][^>]+property=["']og:image["']/i) ||
      [])[1] ?? '';
  const pageBanner = ogImgRaw && !/logo/i.test(ogImgRaw) ? abs(ogImgRaw) : '';

  const events: Array<Record<string, unknown>> = [];
  const nowIso = new Date().toISOString();
  const cutoffIso = new Date(Date.now() - 7 * 86400000).toISOString().slice(0, 10);
  const blocks = [...html.matchAll(/<script[^>]*type=["']application\/ld\+json["'][^>]*>([\s\S]*?)<\/script>/gi)];

  for (const m of blocks) {
    try {
      const parsed = JSON.parse(m[1].trim());
      const candidates = flattenJsonLdCandidates(parsed);

      for (const item of candidates) {
        const typeStr = Array.isArray(item['@type'])
          ? item['@type'].join(',')
          : String(item['@type'] ?? '');
        if (!/Event|ExhibitionEvent|BusinessEvent/i.test(typeStr)) continue;

        const evName = decodeHtml(String(item.name ?? ''));
        const startDate = toIsoDate(item.startDate);
        const endDateRaw = toIsoDate(item.endDate) ?? startDate;
        if (!evName || !startDate || !endDateRaw) continue;
        const endDate = endDateRaw >= startDate ? endDateRaw : startDate;
        if (endDate < cutoffIso || NON_B2B_FILTER.test(evName)) continue;

        const loc = (typeof item.location === 'object' && item.location ? item.location : {}) as Record<string, unknown>;
        const addr = (typeof loc.address === 'object' && loc.address ? loc.address : {}) as Record<string, unknown>;
        const geo = (typeof loc.geo === 'object' && loc.geo ? loc.geo : {}) as Record<string, unknown>;
        const orgRaw = Array.isArray(item.organizer) ? item.organizer[0] : item.organizer;
        const org = (typeof orgRaw === 'object' && orgRaw ? orgRaw : {}) as Record<string, unknown>;
        const imgRaw = Array.isArray(item.image) ? item.image[0] : item.image;

        const rawCountry =
          typeof addr.addressCountry === 'string'
            ? addr.addressCountry.trim()
            : typeof (addr.addressCountry as Record<string, unknown> | undefined)?.name === 'string'
              ? String((addr.addressCountry as Record<string, unknown>).name).trim()
              : '';
        const country = !rawCountry || /^(IN|IND|INDIA)$/i.test(rawCountry) ? 'India' : rawCountry;
        if (country.toLowerCase() !== 'india') continue;

        const city =
          decodeHtml(String(addr.addressLocality ?? defaults.city)) ||
          defaults.city ||
          'New Delhi';
        const state = decodeHtml(String(addr.addressRegion ?? defaults.state));
        const desc = decodeHtml(String(item.description ?? ''));
        const lat = geo.latitude != null ? Number(geo.latitude) : null;
        const lng = geo.longitude != null ? Number(geo.longitude) : null;

        events.push({
          name: evName,
          description: desc,
          industry: classifyIndustry(`${evName} ${desc}`),
          banner_url:
            typeof imgRaw === 'string' && imgRaw.startsWith('http') && !/logo/i.test(imgRaw)
              ? imgRaw
              : pageBanner,
          start_date: startDate,
          end_date: endDate,
          timezone: 'Asia/Kolkata',
          venue_name: decodeHtml(String(loc.name ?? '')),
          address: decodeHtml(String(addr.streetAddress ?? '')),
          city,
          state,
          country: 'India',
          latitude: lat !== null && !Number.isNaN(lat) ? lat : null,
          longitude: lng !== null && !Number.isNaN(lng) ? lng : null,
          organiser_name: decodeHtml(String(org.name ?? '')),
          organiser_website: typeof org.url === 'string' ? org.url : '',
          official_website: typeof item.url === 'string' && item.url.startsWith('http') ? item.url : pageUrl,
          source_url: pageUrl,
          ...(defaults.sourceId ? { source_id: defaults.sourceId } : {}),
          verification_status: 'verified',
          is_published: defaults.isActive,
          last_verified_at: nowIso,
        });
      }
    } catch {
      // Ignore malformed JSON-LD block
    }
  }

  // Also extract official hero banner fallback if og:image isn't present
  let resolvedPageBanner = pageBanner;
  if (!resolvedPageBanner) {
    const imgs = [...html.matchAll(/(?:src|data-src)=["']([^"']+\.(?:jpg|jpeg|png|webp)[^"']*)["']/gi)]
      .map((m) => abs(m[1]))
      .filter((s) => s && !/logo|icon|favicon|facebook|\d+x\d+\./i.test(s));
    resolvedPageBanner =
      imgs.find((s) => /banner|hero|slider|main|background/i.test(s)) || imgs[0] || '';
  }

  // Fallback for official expo homepages without JSON-LD (or with stale-year JSON-LD)
  if (!isDirectoryListingUrl(pageUrl)) {
    const htmlInfo =
      extractPrimaryDatesFromHtml(html, cutoffIso) ??
      extractPrimaryDatesFromHtml(html, null);
    if (htmlInfo && htmlInfo.title && !NON_B2B_FILTER.test(`${htmlInfo.title} ${pageUrl}`)) {
      const jsonLdIsEmpty = events.length === 0;
      const jsonLdIsOlderYear =
        events.length === 1 &&
        htmlInfo.pageYear !== null &&
        Number(String(events[0].start_date).slice(0, 4)) < htmlInfo.pageYear;

      if (jsonLdIsEmpty || jsonLdIsOlderYear) {
        if (jsonLdIsOlderYear) {
          events[0] = {
            ...events[0],
            start_date: htmlInfo.start,
            end_date: htmlInfo.end,
            last_verified_at: nowIso,
          };
        } else {
          const hay = `${htmlInfo.title} ${htmlInfo.description} ${pageUrl}`.toLowerCase();
          let inferredCity = defaults.city.trim();
          let inferredState = defaults.state.trim();
          if (!inferredCity) {
            if (hay.includes('ahmedabad') || hay.includes('gmdc')) {
              inferredCity = 'Ahmedabad';
              inferredState = inferredState || 'Gujarat';
            } else if (hay.includes('surat') || hay.includes('siecc')) {
              inferredCity = 'Surat';
              inferredState = inferredState || 'Gujarat';
            } else if (hay.includes('hyderabad') || hay.includes('hitex')) {
              inferredCity = 'Hyderabad';
              inferredState = inferredState || 'Telangana';
            } else if (hay.includes('mumbai') || hay.includes('nesco') || hay.includes('bombay')) {
              inferredCity = 'Mumbai';
              inferredState = inferredState || 'Maharashtra';
            } else if (hay.includes('bengaluru') || hay.includes('bangalore') || hay.includes('biec')) {
              inferredCity = 'Bengaluru';
              inferredState = inferredState || 'Karnataka';
            } else if (hay.includes('greater noida') || hay.includes('ieml') || hay.includes('indiaexpomart')) {
              inferredCity = 'Greater Noida';
              inferredState = inferredState || 'Uttar Pradesh';
            } else {
              inferredCity = 'New Delhi';
              inferredState = inferredState || 'Delhi';
            }
          }
          events.push({
            name: htmlInfo.title,
            description: htmlInfo.description,
            industry: classifyIndustry(`${htmlInfo.title} ${htmlInfo.description}`),
            banner_url: resolvedPageBanner,
            start_date: htmlInfo.start,
            end_date: htmlInfo.end,
            timezone: 'Asia/Kolkata',
            venue_name: '',
            address: '',
            city: inferredCity,
            state: inferredState,
            country: 'India',
            latitude: null,
            longitude: null,
            organiser_name: '',
            organiser_website: pageUrl,
            official_website: pageUrl,
            source_url: pageUrl,
            ...(defaults.sourceId ? { source_id: defaults.sourceId } : {}),
            verification_status: 'verified',
            is_published: defaults.isActive,
            last_verified_at: nowIso,
          });
        }
      }
    }
  }

  return events;
}

async function fetchEventsFromWebsiteAndSubpages(
  url: string,
  opts: { city: string; state: string; isActive: boolean; sourceId: string | null },
): Promise<{ ok: boolean; events: Array<Record<string, unknown>>; resolvedUrl: string; error: string }> {
  const candidates = buildCandidateUrls(url, opts.city);
  let lastHtml = '';
  let lastUrl = candidates[0];
  let lastErr = '';

  for (const candUrl of candidates) {
    const fetched = await fetchWebsiteHtmlFromAdminServer(candUrl);
    if (!fetched.ok || !fetched.html) {
      lastErr = fetched.error || 'Could not reach website';
      continue;
    }
    lastHtml = fetched.html;
    lastUrl = candUrl;
    const events = extractPageMetaAndEvents(fetched.html, candUrl, opts);
    if (events.length > 0) {
      return { ok: true, events, resolvedUrl: candUrl, error: '' };
    }
  }

  // Fallback: follow up to 8 same-host `/events/...` or `/expo/...` detail links
  if (lastHtml) {
    try {
      const baseHost = new URL(lastUrl).hostname.replace(/^www\./, '');
      const subLinks = [...new Set(
        [...lastHtml.matchAll(/href=["']([^"'#?]+)["']/gi)]
          .map((m) => {
            try {
              return new URL(m[1], lastUrl).href;
            } catch {
              return '';
            }
          })
          .filter((u) => {
            if (!u) return false;
            try {
              const p = new URL(u);
              return (
                p.hostname.replace(/^www\./, '') === baseHost &&
                u !== lastUrl &&
                /\/(events?|expos?|exhibitions?|fairs?)\/[^/]+/i.test(p.pathname) &&
                !/\/(upcoming|past|archive)\.?/i.test(p.pathname)
              );
            } catch {
              return false;
            }
          }),
      )].slice(0, 8);

      const collected: Array<Record<string, unknown>> = [];
      for (const sub of subLinks) {
        const sr = await fetchWebsiteHtmlFromAdminServer(sub);
        if (sr.ok && sr.html) {
          collected.push(...extractPageMetaAndEvents(sr.html, sub, opts));
        }
      }
      if (collected.length > 0) {
        return { ok: true, events: collected, resolvedUrl: lastUrl, error: '' };
      }
    } catch {
      // Ignore sublink errors
    }
    return { ok: true, events: [], resolvedUrl: lastUrl, error: '' };
  }

  return { ok: false, events: [], resolvedUrl: lastUrl, error: lastErr };
}

export async function fetchExpoSources(forceRecheck = false): Promise<ExpoSource[]> {
  if (forceRecheck) {
    expoSourcesSupported = null;
  }

  if (expoSourcesSupported !== false) {
    const { data, error } = await supabase
      .from('expo_sources')
      .select('*')
      .order('is_active', { ascending: false })
      .order('created_at', { ascending: false });

    if (!error) {
      expoSourcesSupported = true;
      return (data ?? []) as ExpoSource[];
    }

    const msg = error.message || '';
    if (msg.includes('expo_sources') || msg.includes('PGRST205') || msg.includes('42P01')) {
      expoSourcesSupported = false;
    } else {
      throw new Error(error.message);
    }
  }

  const { data: expoRows, error: expoErr } = await supabase
    .from('expos')
    .select('id, name, city, state, country, source_url, official_website, is_published, last_verified_at')
    .ilike('country', 'India')
    .order('created_at', { ascending: false });

  if (expoErr) throw new Error(expoErr.message);

  const byHost = new Map<string, ExpoSource>();
  for (const row of expoRows ?? []) {
    const rawUrl = String(row.source_url || row.official_website || '').trim();
    const norm = normalizeUrl(rawUrl);
    if (!norm) continue;
    const host = extractDomain(norm) || norm;
    const existing = byHost.get(host);
    if (existing) {
      existing.last_synced_count += 1;
      if (row.is_published) existing.is_active = true;
    } else {
      byHost.set(host, {
        id: `derived-${host}`,
        name: host.replace(/\.(com|in|org|net).*$/i, '').toUpperCase() === host
          ? String(row.name || host)
          : `${host} (${String(row.city || 'India')})`,
        url: norm,
        city: String(row.city || ''),
        state: String(row.state || ''),
        country: 'India',
        is_active: Boolean(row.is_published ?? true),
        last_synced_at: row.last_verified_at ?? null,
        last_sync_status: 'synced',
        last_sync_message: 'Synced to Admin & Mobile App',
        last_synced_count: 1,
        created_at: new Date().toISOString(),
        updated_at: new Date().toISOString(),
      });
    }
  }

  // Merge any extra 0-event sources tracked locally if `expo_sources` table isn't created yet
  for (const localSrc of readLocalExtraSources()) {
    const host = extractDomain(localSrc.url);
    if (host && !byHost.has(host)) {
      byHost.set(host, localSrc);
    }
  }

  return [...byHost.values()];
}

function eventKey(name: string, startDate: string, city: string): string {
  const normName = name
    .replace(/[–—-]+/g, '-')
    .replace(/\s+/g, ' ')
    .trim()
    .toLowerCase();
  const normCity = city.replace(/\s+/g, ' ').trim().toLowerCase();
  return `${normName}::${startDate.trim()}::${normCity}`;
}

function normalizeExpoBaseName(name: string): string {
  return name
    .toLowerCase()
    .replace(/\b20\d{2}\b/g, ' ')
    .replace(/industrial|engineering|exhibition|international|expo|fair|trade|show|india|ahmedabad|surat|hyderabad|mumbai|bengaluru|delhi/gi, ' ')
    .replace(/[^a-z0-9]+/g, ' ')
    .trim();
}

async function upsertSyncedExposWithDateCorrection(
  rawEvents: Array<Record<string, unknown>>,
  sourceUrl: string,
): Promise<{ newlyAdded: number; updated: number; alreadyFetched: number }> {
  const dedupedMap = new Map<string, Record<string, unknown>>();
  for (const ev of rawEvents) {
    const k = eventKey(String(ev.name), String(ev.start_date), String(ev.city));
    if (!dedupedMap.has(k)) dedupedMap.set(k, ev);
  }
  const uniqueEvents = [...dedupedMap.values()];
  if (uniqueEvents.length === 0) {
    return { newlyAdded: 0, updated: 0, alreadyFetched: 0 };
  }

  const { data: existingExpos } = await supabase
    .from('expos')
    .select('id, name, start_date, end_date, city, banner_url, official_website, source_url')
    .ilike('country', 'India');

  const existingList = (existingExpos ?? []) as Array<{
    id: string;
    name: string;
    start_date: string;
    end_date: string;
    city: string;
    banner_url: string | null;
    official_website: string | null;
    source_url: string | null;
  }>;

  const byExactKey = new Map<string, (typeof existingList)[number]>();
  for (const row of existingList) {
    byExactKey.set(eventKey(row.name, row.start_date, row.city), row);
  }

  const srcDomain = extractDomain(sourceUrl);
  const sameDomainRows = existingList.filter(
    (r) =>
      extractDomain(r.official_website ?? '') === srcDomain ||
      extractDomain(r.source_url ?? '') === srcDomain,
  );

  let newlyAdded = 0;
  let updated = 0;
  let alreadyFetched = 0;
  const toInsert: Array<Record<string, unknown>> = [];

  for (const ev of uniqueEvents) {
    const evName = String(ev.name ?? '');
    const evStart = String(ev.start_date ?? '');
    const evEnd = String(ev.end_date ?? evStart);
    const evCity = String(ev.city ?? '');
    const k = eventKey(evName, evStart, evCity);

    const exact = byExactKey.get(k);
    if (exact) {
      const endChanged = exact.end_date !== evEnd;
      const bannerAdded = !exact.banner_url && Boolean(ev.banner_url);
      if (endChanged || bannerAdded) {
        const patch: Record<string, unknown> = {
          end_date: evEnd,
          last_verified_at: ev.last_verified_at,
          is_published: ev.is_published,
        };
        if (bannerAdded) patch.banner_url = ev.banner_url;
        const { error: upErr } = await supabase.from('expos').update(patch).eq('id', exact.id);
        if (upErr) throw new Error(upErr.message);
        updated++;
      } else {
        alreadyFetched++;
      }
      continue;
    }

    // Match an existing row from the same expo/website whose stored date was wrong/stale
    const evBase = normalizeExpoBaseName(evName);
    const staleMatch =
      sameDomainRows.length === 1 && uniqueEvents.length === 1
        ? sameDomainRows[0]
        : existingList.find((r) => {
            const rBase = normalizeExpoBaseName(r.name);
            const sameDomain =
              extractDomain(r.official_website ?? '') === srcDomain ||
              extractDomain(r.source_url ?? '') === srcDomain;
            return (
              (sameDomain && rBase && evBase && (rBase === evBase || rBase.includes(evBase) || evBase.includes(rBase))) ||
              (r.city.trim().toLowerCase() === evCity.trim().toLowerCase() &&
                rBase &&
                evBase &&
                rBase === evBase)
            );
          });

    if (staleMatch) {
      const datesDiffer = staleMatch.start_date !== evStart || staleMatch.end_date !== evEnd;
      const patch: Record<string, unknown> = {
        start_date: evStart,
        end_date: evEnd,
        last_verified_at: ev.last_verified_at,
        source_url: ev.source_url,
        is_published: ev.is_published,
      };
      if (!staleMatch.banner_url && ev.banner_url) patch.banner_url = ev.banner_url;
      const { error: fixErr } = await supabase.from('expos').update(patch).eq('id', staleMatch.id);
      if (fixErr) throw new Error(fixErr.message);
      if (datesDiffer) updated++;
      else alreadyFetched++;
      continue;
    }

    toInsert.push(ev);
    newlyAdded++;
  }

  if (toInsert.length > 0) {
    const { error: upsertErr } = await supabase
      .from('expos')
      .upsert(toInsert, { onConflict: 'name,start_date,city' });
    if (upsertErr) throw new Error(upsertErr.message);
  }

  return { newlyAdded, updated, alreadyFetched };
}

export async function addExpoSource(input: {
  name: string;
  url: string;
  city: string;
  state: string;
  is_active: boolean;
}): Promise<{ syncedCount: number; alreadySyncedCount: number; syncNote: string }> {
  const cleanUrl = normalizeUrl(input.url);
  const { data: userRes } = await supabase.auth.getUser();

  let sourceId: string | null = null;

  if (expoSourcesSupported !== false) {
    const { data: srcData, error: srcErr } = await supabase
      .from('expo_sources')
      .insert({
        name: input.name.trim(),
        url: cleanUrl,
        city: input.city.trim(),
        state: input.state.trim(),
        country: 'India',
        is_active: input.is_active,
        created_by: userRes.user?.id ?? null,
      })
      .select()
      .single();

    if (!srcErr && srcData) {
      expoSourcesSupported = true;
      sourceId = (srcData as ExpoSource).id;
    } else if (
      srcErr &&
      (srcErr.message.includes('expo_sources') ||
        srcErr.message.includes('PGRST205') ||
        srcErr.message.includes('42P01'))
    ) {
      expoSourcesSupported = false;
    } else if (srcErr) {
      if (srcErr.message.toLowerCase().includes('duplicate') || srcErr.code === '23505') {
        return {
          syncedCount: 0,
          alreadySyncedCount: 1,
          syncNote: `Website "${cleanUrl}" is already added. Click Sync to refresh events.`,
        };
      }
      throw new Error(srcErr.message);
    }
  }

  // Fetch REAL expos from the website (supports HTML dates, JSON-LD, Eventbrite, AllEvents, IEML, HITEX)
  const fetched = await fetchEventsFromWebsiteAndSubpages(cleanUrl, {
    city: input.city.trim(),
    state: input.state.trim(),
    isActive: input.is_active,
    sourceId,
  });

  if (fetched.events.length === 0 && sourceId && edgeSyncAvailable !== false) {
    try {
      const { data: edgeData, error: edgeErr } = await supabase.functions.invoke('sync-expos', {
        body: { action: 'sync_single_source', source_id: sourceId },
      });
      if (!edgeErr && edgeData) {
        edgeSyncAvailable = true;
        const n = Number(edgeData?.synced ?? 0);
        return {
          syncedCount: n,
          alreadySyncedCount: 0,
          syncNote: n > 0 ? `Synced ${n} expo(s) via backend.` : 'Website added & checked via backend.',
        };
      }
      edgeSyncAvailable = false;
    } catch {
      edgeSyncAvailable = false;
    }
  }

  const { newlyAdded, updated, alreadyFetched } = await upsertSyncedExposWithDateCorrection(
    fetched.events,
    cleanUrl,
  );
  const totalMatchedOrSaved = newlyAdded + updated + alreadyFetched;

  if (expoSourcesSupported === true && sourceId) {
    await supabase
      .from('expo_sources')
      .update({
        url: fetched.resolvedUrl || cleanUrl,
        last_synced_at: new Date().toISOString(),
        last_sync_status: totalMatchedOrSaved > 0 ? 'synced' : fetched.ok ? 'reachable' : 'unreachable',
        last_sync_message:
          newlyAdded > 0
            ? `Synced ${newlyAdded} expo(s) to Admin & Mobile App`
            : updated > 0
              ? `Updated dates for ${updated} expo(s)`
              : alreadyFetched > 0
                ? `Already fetched (${alreadyFetched} active)`
                : fetched.error || 'No India business expos found on this URL',
        last_synced_count: totalMatchedOrSaved,
      })
      .eq('id', sourceId);
  } else if (totalMatchedOrSaved === 0) {
    saveLocalExtraSource({
      id: `derived-${extractDomain(cleanUrl)}`,
      name: input.name.trim(),
      url: fetched.resolvedUrl || cleanUrl,
      city: input.city.trim(),
      state: input.state.trim(),
      country: 'India',
      is_active: input.is_active,
      last_synced_at: new Date().toISOString(),
      last_sync_status: fetched.ok ? 'reachable' : 'unreachable',
      last_sync_message: fetched.error || 'No India business expos found on this URL',
      last_synced_count: 0,
      created_at: new Date().toISOString(),
      updated_at: new Date().toISOString(),
    });
  }

  let syncNote: string;
  if (newlyAdded > 0 && alreadyFetched > 0) {
    syncNote = `Fetched & added ${newlyAdded} new India expo(s) (${alreadyFetched} already fetched) — visible in /expos & Mobile App!`;
  } else if (newlyAdded > 0) {
    syncNote = `Added website & synced ${newlyAdded} India expo(s) to Admin /expos & Mobile App!`;
  } else if (updated > 0) {
    syncNote = `Added website & updated live dates for ${updated} expo(s) in Admin /expos & Mobile App!`;
  } else if (alreadyFetched > 0) {
    syncNote = `Already fetched — ${alreadyFetched} expo(s) from this website are already live in /expos & Mobile App.`;
  } else {
    syncNote = fetched.ok
      ? 'Website saved, but no structured India business expos were found on this page. Try an India / Events page URL.'
      : `Website saved (${fetched.error || 'could not reach page'}).`;
  }

  return { syncedCount: newlyAdded + updated, alreadySyncedCount: alreadyFetched, syncNote };
}

export async function toggleExpoSourceActive(
  source: ExpoSource,
  nextActive: boolean,
): Promise<{ syncedCount: number }> {
  const isDerived = source.id.startsWith('derived-');

  if (!isDerived) {
    const { error } = await supabase
      .from('expo_sources')
      .update({ is_active: nextActive })
      .eq('id', source.id);

    if (error) throw new Error(error.message);

    await supabase
      .from('expos')
      .update({ is_published: nextActive })
      .eq('source_id', source.id);
  }

  const domain = extractDomain(source.url);
  if (domain) {
    const { error: domErr } = await supabase
      .from('expos')
      .update({ is_published: nextActive })
      .or(`source_url.ilike.%${domain}%,official_website.ilike.%${domain}%`);
    if (domErr) throw new Error(domErr.message);
  }

  if (nextActive) {
    try {
      const res = await syncSingleExpoSource(source);
      return { syncedCount: res.synced };
    } catch {
      return { syncedCount: 0 };
    }
  }

  return { syncedCount: 0 };
}

export async function syncSingleExpoSource(
  sourceIdOrObj: string | ExpoSource,
): Promise<{ synced: number; alreadyFetched: number; message: string }> {
  const isObj = typeof sourceIdOrObj !== 'string';
  const sourceId = isObj ? sourceIdOrObj.id : sourceIdOrObj;
  const isDerived = sourceId.startsWith('derived-');

  if (isObj) {
    const fetched = await fetchEventsFromWebsiteAndSubpages(sourceIdOrObj.url, {
      city: sourceIdOrObj.city,
      state: sourceIdOrObj.state,
      isActive: sourceIdOrObj.is_active,
      sourceId: isDerived ? null : sourceId,
    });

    if (fetched.ok && fetched.events.length > 0) {
      const { newlyAdded, updated, alreadyFetched } = await upsertSyncedExposWithDateCorrection(
        fetched.events,
        sourceIdOrObj.url,
      );
      if (!isDerived && expoSourcesSupported === true) {
        await supabase
          .from('expo_sources')
          .update({
            last_synced_at: new Date().toISOString(),
            last_sync_status: 'synced',
            last_sync_message:
              newlyAdded > 0
                ? `Synced ${newlyAdded} new expo(s)`
                : updated > 0
                  ? `Updated live dates on ${updated} expo(s)`
                  : `Already up to date (${alreadyFetched} expo(s))`,
            last_synced_count: newlyAdded + updated + alreadyFetched,
          })
          .eq('id', sourceId);
      }

      if (newlyAdded > 0 && updated > 0) {
        return {
          synced: newlyAdded + updated,
          alreadyFetched,
          message: `Synced ${newlyAdded} new expo(s) & updated dates for ${updated} expo(s).`,
        };
      }
      if (newlyAdded > 0) {
        return {
          synced: newlyAdded,
          alreadyFetched,
          message: `Synced ${newlyAdded} new expo(s) (${alreadyFetched} already fetched).`,
        };
      }
      if (updated > 0) {
        return {
          synced: updated,
          alreadyFetched,
          message: `Updated live dates on ${updated} expo(s)!`,
        };
      }
      return {
        synced: 0,
        alreadyFetched,
        message: `Already fetched — ${alreadyFetched} expo(s) are already up to date.`,
      };
    }

    if (!fetched.ok) {
      return {
        synced: 0,
        alreadyFetched: sourceIdOrObj.last_synced_count,
        message:
          sourceIdOrObj.last_synced_count > 0
            ? `Already fetched (${sourceIdOrObj.last_synced_count} active in Admin & Mobile App).`
            : fetched.error || 'Could not reach website.',
      };
    }
  }

  // Fallback to Supabase Edge Function only if direct local fetch returned no structured events
  if (!isDerived && edgeSyncAvailable !== false) {
    try {
      const { data, error } = await supabase.functions.invoke('sync-expos', {
        body: { action: 'sync_single_source', source_id: sourceId },
      });
      if (!error && data) {
        edgeSyncAvailable = true;
        const n = Number(data?.synced ?? 0);
        return {
          synced: n,
          alreadyFetched: 0,
          message: n > 0 ? `Synced ${n} expo(s).` : 'Already up to date.',
        };
      }
      edgeSyncAvailable = false;
    } catch {
      edgeSyncAvailable = false;
    }
  }

  return {
    synced: 0,
    alreadyFetched: isObj ? sourceIdOrObj.last_synced_count : 0,
    message:
      isObj && sourceIdOrObj.last_synced_count > 0
        ? `Already fetched — ${sourceIdOrObj.last_synced_count} expo(s) already active.`
        : 'Site reachable (no India business expos found on page).',
  };
}

export async function syncAllActiveExpoSources(): Promise<{
  synced: number;
  alreadyFetched: number;
  sourcesChecked: number;
}> {
  const sources = await fetchExpoSources();
  const active = sources.filter((s) => s.is_active);
  let newTotal = 0;
  let alreadyTotal = 0;

  for (const s of active) {
    const res = await syncSingleExpoSource(s);
    newTotal += res.synced;
    alreadyTotal += res.alreadyFetched;
  }

  return { synced: newTotal, alreadyFetched: alreadyTotal, sourcesChecked: active.length };
}

export async function deleteExpoSource(source: ExpoSource): Promise<void> {
  const isDerived = source.id.startsWith('derived-');
  const domain = extractDomain(source.url);

  if (!isDerived) {
    const { error } = await supabase.from('expo_sources').delete().eq('id', source.id);
    if (error) throw new Error(error.message);
  } else {
    removeLocalExtraSource(source.url);
  }

  if (domain) {
    const { error: delExposErr } = await supabase
      .from('expos')
      .delete()
      .or(
        `source_url.ilike.https://${domain}%,source_url.ilike.http://${domain}%,official_website.ilike.https://${domain}%,official_website.ilike.http://${domain}%`,
      );
    if (delExposErr) throw new Error(delExposErr.message);
  }
}

export async function fetchAdminExpos(): Promise<ExpoRecord[]> {
  const { data, error } = await supabase
    .from('expos')
    .select('*')
    .ilike('country', 'India')
    .order('start_date', { ascending: true });

  if (error) throw new Error(error.message);
  return (data ?? []) as ExpoRecord[];
}

export async function upsertAdminExpo(
  payload: Partial<ExpoRecord> & { id?: string },
): Promise<void> {
  const cleanPayload = {
    name: payload.name?.trim() ?? '',
    description: payload.description?.trim() ?? '',
    industry: payload.industry ?? 'General Business',
    banner_url: payload.banner_url?.trim() ?? '',
    start_date: payload.start_date,
    end_date: payload.end_date || payload.start_date,
    timezone: 'Asia/Kolkata',
    venue_name: payload.venue_name?.trim() ?? '',
    address: payload.address?.trim() ?? '',
    city: payload.city?.trim() ?? '',
    state: payload.state?.trim() ?? '',
    country: 'India',
    organiser_name: payload.organiser_name?.trim() ?? '',
    organiser_website: normalizeUrl(payload.organiser_website ?? ''),
    visitor_registration_status: payload.visitor_registration_status ?? 'unknown',
    visitor_registration_url: normalizeUrl(payload.visitor_registration_url ?? ''),
    exhibitor_registration_status: payload.exhibitor_registration_status ?? 'unknown',
    exhibitor_registration_url: normalizeUrl(payload.exhibitor_registration_url ?? ''),
    official_website: normalizeUrl(payload.official_website ?? ''),
    source_url: normalizeUrl(payload.source_url ?? payload.official_website ?? ''),
    verification_status: payload.verification_status ?? 'verified',
    is_published: payload.is_published ?? true,
    is_featured: payload.is_featured ?? false,
    last_verified_at: new Date().toISOString(),
  };

  if (payload.id) {
    const { error } = await supabase
      .from('expos')
      .update(cleanPayload)
      .eq('id', payload.id);
    if (error) throw new Error(error.message);
  } else {
    // Prevent adding duplicate expos (same normalized name + start_date + city)
    const { data: existingRows } = await supabase
      .from('expos')
      .select('id, name, start_date, city')
      .eq('start_date', cleanPayload.start_date);
    const targetKey = eventKey(
      cleanPayload.name,
      String(cleanPayload.start_date ?? ''),
      cleanPayload.city,
    );
    const duplicate = (existingRows ?? []).find(
      (r) =>
        eventKey(
          String(r.name ?? ''),
          String(r.start_date ?? ''),
          String(r.city ?? ''),
        ) === targetKey,
    );
    if (duplicate) {
      throw new Error(
        `Duplicate expo: "${cleanPayload.name}" on ${cleanPayload.start_date} in ${cleanPayload.city || 'India'} already exists.`,
      );
    }

    const { error } = await supabase.from('expos').insert(cleanPayload);
    if (error) throw new Error(error.message);
  }
}

export async function toggleExpoPublished(id: string, nextPublished: boolean): Promise<void> {
  const { error } = await supabase
    .from('expos')
    .update({ is_published: nextPublished })
    .eq('id', id);
  if (error) throw new Error(error.message);
}

export async function deleteExpoRecord(id: string): Promise<void> {
  const { error } = await supabase.from('expos').delete().eq('id', id);
  if (error) throw new Error(error.message);
}
