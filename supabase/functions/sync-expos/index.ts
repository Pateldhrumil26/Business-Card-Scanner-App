import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient, SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.39.7";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

const AUTO_SYNC_COOLDOWN_HOURS = 12;

const CITY_COORDS: Record<string, { state: string; lat: number; lng: number }> = {
  "greater noida": { state: "Uttar Pradesh", lat: 28.4614, lng: 77.5005 },
  "noida": { state: "Uttar Pradesh", lat: 28.5355, lng: 77.3910 },
  "new delhi": { state: "Delhi", lat: 28.6186, lng: 77.2435 },
  "delhi": { state: "Delhi", lat: 28.6186, lng: 77.2435 },
  "hyderabad": { state: "Telangana", lat: 17.4706, lng: 78.3773 },
  "ahmedabad": { state: "Gujarat", lat: 23.0402, lng: 72.5416 },
  "gandhinagar": { state: "Gujarat", lat: 23.2156, lng: 72.6369 },
  "surat": { state: "Gujarat", lat: 21.1422, lng: 72.7966 },
  "mumbai": { state: "Maharashtra", lat: 19.1511, lng: 72.8535 },
  "pune": { state: "Maharashtra", lat: 18.5204, lng: 73.8567 },
  "bengaluru": { state: "Karnataka", lat: 13.0623, lng: 77.4758 },
  "bangalore": { state: "Karnataka", lat: 13.0623, lng: 77.4758 },
  "chennai": { state: "Tamil Nadu", lat: 13.0827, lng: 80.2707 },
  "kolkata": { state: "West Bengal", lat: 22.5726, lng: 88.3639 },
  "coimbatore": { state: "Tamil Nadu", lat: 11.0168, lng: 76.9558 },
  "dahej": { state: "Gujarat", lat: 21.7145, lng: 72.5852 },
  "vadodara": { state: "Gujarat", lat: 22.3072, lng: 73.1812 },
  "rajkot": { state: "Gujarat", lat: 22.3039, lng: 70.8022 },
  "gurugram": { state: "Haryana", lat: 28.4595, lng: 77.0266 },
  "gurgaon": { state: "Haryana", lat: 28.4595, lng: 77.0266 },
  "faridabad": { state: "Haryana", lat: 28.4089, lng: 77.3178 },
  "jaipur": { state: "Rajasthan", lat: 26.9124, lng: 75.7873 },
  "indore": { state: "Madhya Pradesh", lat: 22.7196, lng: 75.8577 },
  "nagpur": { state: "Maharashtra", lat: 21.1458, lng: 79.0882 },
  "kochi": { state: "Kerala", lat: 9.9312, lng: 76.2673 },
  "chandigarh": { state: "Chandigarh", lat: 30.7333, lng: 76.7794 },
  "lucknow": { state: "Uttar Pradesh", lat: 26.8467, lng: 80.9462 },
  "bhopal": { state: "Madhya Pradesh", lat: 23.2599, lng: 77.4126 },
  "goa": { state: "Goa", lat: 15.2993, lng: 74.1240 },
};

const INDUSTRY_KEYWORDS: Array<[string, string[]]> = [
  ["LED & Lighting", ["led ", "led expo", "lighting", "luminaire", "illumination", "lamp", "light india"]],
  ["Manufacturing & Engineering", ["machinery", "engineering", "manufacturing", "plast", "plastic", "polymer", "rubber", "cement", "print", "pack", "corrupack", "pu tech", "boiler", "metal", "steel", "foundry", "tool", "engiexpo", "imtex", "himtex", "chemical", "chemtech", "glass", "hardware", "wood"]],
  ["Textiles & Apparel", ["textile", "garment", "apparel", "fabric", "yarn", "weaving", "sitex", "fashion", "leather", "footwear", "handloom"]],
  ["Healthcare & Pharma", ["pharma", "medical", "medtech", "healthcare", "hospital", "biotech", "dental", "cphi", "endo", "med expo", "diagnostic", "surgical", "lab "]],
  ["Food & Hospitality", ["food", "indusfood", "hospitality", "bakery", "dairy", "beverage", "aahar", "agri", "agriculture", "hotel", "horeca", "organic"]],
  ["Energy & Electrical", ["solar", "power", "electrical", "energy", "battery", "elecrama", "renewable", "switchgear", "cable", "wire", "waste 2 wealth", "waste2wealth"]],
  ["Automotive & Mobility", ["automotive", "automobile", "auto expo", "ev expo", "electric vehicle", "tyre", "logistics", "warehouse", "supply chain", "transport"]],
  ["Finance & Fintech", ["finance", "fintech", "trading", "investment", "finbridge", "banking", "insurance"]],
  ["Technology & AI", ["software", "cyber", "cloud", "electronics", "semiconductor", "startup", "ai ", "tech expo", "iot", "telecom", "digital", "saas", "convergence"]],
  ["Industrial Automation", ["automation", "robotics", "cnc", "laser", "metrology", "pneumatic", "hydraulic", "instrumentation"]],
  ["Construction & Real Estate", ["construction", "building", "ceramic", "architecture", "infra", "infrastructure", "design show", "interior", "furniture", "real estate"]],
];

const NON_B2B_FILTER = /bhakti|hyrox|marathon|concert|music fest|santopia|religious/i;

interface ExpoSourceRow {
  id: string;
  name: string;
  url: string;
  city: string;
  state: string;
  is_active: boolean;
}

function decodeHtml(str: string): string {
  return str
    .replace(/&#038;|&amp;/gi, "&")
    .replace(/&#8211;|&ndash;/gi, "–")
    .replace(/&#8212;|&mdash;/gi, "—")
    .replace(/&#39;|&#039;|&apos;/gi, "'")
    .replace(/&quot;/gi, '"')
    .replace(/&lt;/gi, "<")
    .replace(/&gt;/gi, ">")
    .replace(/&nbsp;/gi, " ")
    .replace(/\s+/g, " ")
    .trim();
}

function isValidHttpUrl(value: unknown): value is string {
  if (typeof value !== "string" || !value.trim()) return false;
  try {
    const u = new URL(value.trim());
    return (u.protocol === "http:" || u.protocol === "https:") && u.hostname.includes(".");
  } catch {
    return false;
  }
}

const MONTH_MAP: Record<string, number> = {
  jan: 1, january: 1, feb: 2, february: 2, mar: 3, march: 3, apr: 4, april: 4,
  may: 5, jun: 6, june: 6, jul: 7, july: 7, aug: 8, august: 8,
  sep: 9, sept: 9, september: 9, oct: 10, october: 10, nov: 11, november: 11, dec: 12, december: 12,
};

function pad2(n: number): string {
  return String(n).padStart(2, "0");
}

function makeIsoDate(year: number, month: number, day: number): string | null {
  if (year < 2020 || year > 2035 || month < 1 || month > 12 || day < 1 || day > 31) return null;
  const d = new Date(Date.UTC(year, month - 1, day));
  if (d.getUTCFullYear() !== year || d.getUTCMonth() !== month - 1 || d.getUTCDate() !== day) return null;
  return `${year}-${pad2(month)}-${pad2(day)}`;
}

function toIsoDate(value: unknown): string | null {
  if (typeof value !== "string" || !value.trim()) return null;
  const s = value.trim();
  if (/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(?::\d{2})?(?:\.\d+)?(?:Z|\+00:00)$/i.test(s)) {
    const dt = new Date(s);
    if (!Number.isNaN(dt.getTime())) {
      const ist = new Date(dt.getTime() + 330 * 60 * 1000);
      return makeIsoDate(ist.getUTCFullYear(), ist.getUTCMonth() + 1, ist.getUTCDate());
    }
  }
  const m = s.match(/^(\d{4})-(\d{2})-(\d{2})/);
  if (m) return makeIsoDate(Number(m[1]), Number(m[2]), Number(m[3]));
  const dmy = s.match(/\b(\d{1,2})(?:st|nd|rd|th)?\s+(Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|Jun(?:e)?|Jul(?:y)?|Aug(?:ust)?|Sep(?:t(?:ember)?)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)\s*,?\s*(202\d|203\d)\b/i);
  if (dmy) {
    const mon = MONTH_MAP[dmy[2].toLowerCase()];
    if (mon) return makeIsoDate(Number(dmy[3]), mon, Number(dmy[1]));
  }
  const mdy = s.match(/\b(Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|Jun(?:e)?|Jul(?:y)?|Aug(?:ust)?|Sep(?:t(?:ember)?)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)\s+(\d{1,2})(?:st|nd|rd|th)?\s*,?\s*(202\d|203\d)\b/i);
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
  const text = decodeHtml(rawText.replace(/&#8211;|&ndash;/gi, "–").replace(/&#8212;|&mdash;/gi, "—"));
  const candidates: Array<{ start: string; end: string; score: number }> = [];
  const add = (start: string | null, end: string | null, score: number) => {
    if (!start || !end || end < start) return;
    if (cutoffIso && end < cutoffIso) return;
    candidates.push({ start, end, score });
  };
  for (const m of text.matchAll(/\b(\d{1,2})(?:st|nd|rd|th)?\s+(Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|Jun(?:e)?|Jul(?:y)?|Aug(?:ust)?|Sep(?:t(?:ember)?)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)(?:\s*,?\s*(202\d|203\d))?\s*(?:[-–—|]|to)\s*(\d{1,2})(?:st|nd|rd|th)?\s+(Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|Jun(?:e)?|Jul(?:y)?|Aug(?:ust)?|Sep(?:t(?:ember)?)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)\s*,?\s*(202\d|203\d)?\b/gi)) {
    const y2 = Number(m[6] || m[3] || fallbackYear);
    const y1 = Number(m[3] || y2);
    const mon1 = MONTH_MAP[m[2].toLowerCase()];
    const mon2 = MONTH_MAP[m[5].toLowerCase()];
    if (y1 && y2 && mon1 && mon2) add(makeIsoDate(y1, mon1, Number(m[1])), makeIsoDate(y2, mon2, Number(m[4])), m[6] ? 10 : 7);
  }
  for (const m of text.matchAll(/\b(\d{1,2}(?:st|nd|rd|th)?(?:\s*(?:[-–—|,&]|to)\s*\d{1,2}(?:st|nd|rd|th)?)+)\s+(Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|Jun(?:e)?|Jul(?:y)?|Aug(?:ust)?|Sep(?:t(?:ember)?)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)(?:\s*,?\s*(202\d|203\d))?\b/gi)) {
    const nums = [...m[1].matchAll(/\d{1,2}/g)].map((x) => Number(x[0])).filter((n) => n >= 1 && n <= 31);
    const mon = MONTH_MAP[m[2].toLowerCase()];
    const yr = Number(m[3] || fallbackYear);
    if (nums.length >= 2 && mon && yr && nums[nums.length - 1] >= nums[0] && nums[nums.length - 1] - nums[0] <= 15) {
      add(makeIsoDate(yr, mon, nums[0]), makeIsoDate(yr, mon, nums[nums.length - 1]), m[3] ? 10 : 6);
    }
  }
  for (const m of text.matchAll(/\b(Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|Jun(?:e)?|Jul(?:y)?|Aug(?:ust)?|Sep(?:t(?:ember)?)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)\s+(\d{1,2}(?:st|nd|rd|th)?(?:\s*(?:[-–—|,&]|to|\s)\s*\d{1,2}(?:st|nd|rd|th)?(?!:))+)(?:\s*,?\s*(202\d|203\d))?\b/gi)) {
    const nums = [...m[2].matchAll(/\d{1,2}/g)].map((x) => Number(x[0])).filter((n) => n >= 1 && n <= 31);
    const mon = MONTH_MAP[m[1].toLowerCase()];
    const yr = Number(m[3] || fallbackYear);
    if (nums.length >= 2 && mon && yr && nums[nums.length - 1] >= nums[0] && nums[nums.length - 1] - nums[0] <= 10) {
      add(makeIsoDate(yr, mon, nums[0]), makeIsoDate(yr, mon, nums[nums.length - 1]), m[3] ? 10 : 6);
    }
  }
  const singleDates: Array<{ iso: string; index: number }> = [];
  for (const m of text.matchAll(/\b(\d{1,2})(?:st|nd|rd|th)?\s+(Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|Jun(?:e)?|Jul(?:y)?|Aug(?:ust)?|Sep(?:t(?:ember)?)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)\s*,?\s*(202\d|203\d)\b/gi)) {
    const mon = MONTH_MAP[m[2].toLowerCase()];
    const iso = mon ? makeIsoDate(Number(m[3]), mon, Number(m[1])) : null;
    if (iso) singleDates.push({ iso, index: m.index ?? 0 });
  }
  for (let i = 0; i < singleDates.length - 1; i++) {
    const a = singleDates[i], b = singleDates[i + 1];
    if (b.index - a.index <= 120 && b.iso >= a.iso && (Date.parse(b.iso) - Date.parse(a.iso)) / 86400000 <= 14) {
      add(a.iso, b.iso, 8);
    }
  }
  if (singleDates.length > 0) add(singleDates[0].iso, singleDates[0].iso, 3);
  candidates.sort((a, b) => b.score - a.score);
  return candidates[0] ?? null;
}

function extractPrimaryDatesFromHtml(html: string, cutoffIso: string | null) {
  const titleRaw = (html.match(/<title[^>]*>([\s\S]*?)<\/title>/i) || [])[1] || "";
  const ogTitleRaw = (html.match(/<meta[^>]+property=["']og:title["'][^>]+content=["']([^"']+)["']/i) || [])[1] || "";
  const metaDescRaw = (html.match(/<meta[^>]+(?:name=["']description["']|property=["']og:description["'])[^>]+content=["']([^"']+)["']/i) || [])[1] || "";
  const h1Raw = ((html.match(/<h1[^>]*>([\s\S]*?)<\/h1>/i) || [])[1] || "").replace(/<[^>]+>/g, " ");
  const title = decodeHtml(ogTitleRaw || titleRaw || h1Raw).split("|")[0].trim();
  const description = decodeHtml(metaDescRaw);
  const yearMatch = `${titleRaw} ${ogTitleRaw} ${metaDescRaw} ${h1Raw}`.match(/\b(202[5-9]|203\d)\b/) ||
    html.match(/targetDate\s*=\s*new\s+Date\(['"](202[5-9]|203\d)-/i) ||
    html.match(/\b(202[5-9]|203\d)\b/);
  const fallbackYear = yearMatch ? Number(yearMatch[1]) : new Date().getFullYear();
  const headerRange = extractDateRangeFromText(`${titleRaw} ${ogTitleRaw} ${metaDescRaw}`, fallbackYear, cutoffIso);
  if (headerRange) return { ...headerRange, title, description, pageYear: yearMatch ? Number(yearMatch[1]) : null };
  const visibleText = html.replace(/<script[\s\S]*?<\/script>/gi, " ").replace(/<style[\s\S]*?<\/style>/gi, " ").replace(/<!--[\s\S]*?-->/g, " ").replace(/<[^>]+>/g, " ").replace(/\s+/g, " ").slice(0, 20000);
  const bodyRange = extractDateRangeFromText(visibleText, fallbackYear, cutoffIso);
  if (bodyRange) return { ...bodyRange, title, description, pageYear: yearMatch ? Number(yearMatch[1]) : null };
  return null;
}

function classifyIndustry(text: string): string {
  const lower = text.toLowerCase();
  for (const [industry, words] of INDUSTRY_KEYWORDS) {
    if (words.some((w) => lower.includes(w))) return industry;
  }
  return "General Business";
}

function inferCityFromContext(city: string, venue: string, address: string, sourceUrl: string): string {
  const c = decodeHtml(city);
  if (c && c.toLowerCase() !== "india") return c;
  const hay = `${venue} ${address} ${sourceUrl}`.toLowerCase();
  if (hay.includes("greater noida") || hay.includes("indiaexpomart") || hay.includes("knowledge park")) return "Greater Noida";
  if (hay.includes("hitex") || hay.includes("hyderabad") || hay.includes("madhapur")) return "Hyderabad";
  if (hay.includes("dwarka") || hay.includes("pragati") || hay.includes("new delhi")) return "New Delhi";
  if (hay.includes("mumbai") || hay.includes("goregaon") || hay.includes("nesco")) return "Mumbai";
  if (hay.includes("bengaluru") || hay.includes("bangalore") || hay.includes("biec")) return "Bengaluru";
  if (hay.includes("ahmedabad") || hay.includes("gmdc")) return "Ahmedabad";
  if (hay.includes("surat") || hay.includes("siecc")) return "Surat";
  return "New Delhi";
}

function extractBannerFromHtml(html: string, pageUrl: string): string {
  const abs = (u: string) => {
    try { return new URL(u.replace(/&amp;/g, "&"), pageUrl).href; } catch { return ""; }
  };
  const badImg = /logo|icon|favicon|avatar|badge|sponsor|partner|sprite|arrow|button|loader|placeholder|pixel|1x1|facebook|instagram|linkedin|youtube|twitter|whatsapp|\d+x\d+\./i;

  const og =
    (html.match(/<meta[^>]+property=["']og:image["'][^>]+content=["']([^"']+)["']/i) ||
      html.match(/<meta[^>]+content=["']([^"']+)["'][^>]+property=["']og:image["']/i) ||
      html.match(/<meta[^>]+name=["']twitter:image["'][^>]+content=["']([^"']+)["']/i) ||
      html.match(/<meta[^>]+content=["']([^"']+)["'][^>]+name=["']twitter:image["']/i) ||
      [])[1];
  const ogAbs = og ? abs(og) : "";
  if (ogAbs && !badImg.test(ogAbs)) return ogAbs;

  const imgs = [...html.matchAll(/(?:src|data-src|data-lazy-src)=["']([^"']+\.(?:jpg|jpeg|png|webp)[^"']*)["']/gi)]
    .map((m) => abs(m[1]))
    .filter((s) => s && !badImg.test(s));

  const preferred = imgs.find((s) => /banner|hero|slider|cover|poster|exhibition|expo|main|background/i.test(s));
  return preferred || imgs[0] || ogAbs;
}

function extractSchemaOrgEvents(
  html: string,
  sourceUrl: string,
  defaults?: { sourceId?: string; city?: string; state?: string; venueName?: string; organiserName?: string },
) {
  const pageBanner = extractBannerFromHtml(html, sourceUrl);
  const scripts = [...html.matchAll(/<script[^>]*type=["']application\/ld\+json["'][^>]*>([\s\S]*?)<\/script>/gi)];
  const nowIso = new Date().toISOString();
  const cutoffIso = new Date(Date.now() - 7 * 24 * 60 * 60 * 1000).toISOString().slice(0, 10);
  const results: Array<Record<string, unknown>> = [];

  for (const match of scripts) {
    try {
      const parsed = JSON.parse(match[1].trim());
      const candidates: Array<Record<string, unknown>> = [];
      const visit = (node: unknown) => {
        if (!node) return;
        if (Array.isArray(node)) {
          for (const x of node) visit(x);
          return;
        }
        if (typeof node !== "object") return;
        const obj = node as Record<string, unknown>;
        if (Array.isArray(obj["@graph"])) visit(obj["@graph"]);
        if (Array.isArray(obj.itemListElement)) {
          for (const el of obj.itemListElement) {
            if (el && typeof el === "object" && "item" in (el as Record<string, unknown>)) {
              visit((el as Record<string, unknown>).item);
            } else {
              visit(el);
            }
          }
        }
        candidates.push(obj);
      };
      visit(parsed);

      for (const item of candidates) {
        if (!item || typeof item !== "object") continue;
        const type = Array.isArray(item["@type"]) ? item["@type"].join(",") : String(item["@type"] ?? "");
        if (!/Event|ExhibitionEvent|BusinessEvent/i.test(type)) continue;

        const name = decodeHtml(String(item.name ?? ""));
        const startDate = toIsoDate(item.startDate);
        const endDateRaw = toIsoDate(item.endDate) ?? startDate;
        if (!name || !startDate || !endDateRaw) continue;
        const endDate = endDateRaw >= startDate ? endDateRaw : startDate;

        if (endDate < cutoffIso || NON_B2B_FILTER.test(name)) continue;

        const loc = typeof item.location === "object" && item.location !== null ? item.location : {};
        const addr = typeof loc.address === "object" && loc.address !== null ? loc.address : {};
        const org = Array.isArray(item.organizer) ? item.organizer[0] : (item.organizer ?? {});
        const imgRaw = Array.isArray(item.image) ? item.image[0] : item.image;

        const rawCountry = typeof addr.addressCountry === "string"
          ? addr.addressCountry.trim()
          : (typeof addr.addressCountry?.name === "string" ? addr.addressCountry.name.trim() : "");
        const country = (!rawCountry || /^(IN|IND|INDIA)$/i.test(rawCountry)) ? "India" : rawCountry;
        if (country.toLowerCase() !== "india") continue;

        const venueName = decodeHtml(String(loc.name ?? defaults?.venueName ?? ""));
        const address = decodeHtml(String(addr.streetAddress ?? ""));
        const city = inferCityFromContext(
          String(addr.addressLocality ?? defaults?.city ?? ""),
          venueName,
          address,
          sourceUrl,
        );
        const coord = CITY_COORDS[city.toLowerCase()];
        const state = decodeHtml(String(addr.addressRegion ?? defaults?.state ?? coord?.state ?? ""));
        const desc = decodeHtml(String(item.description ?? ""));
        const resolvedImg = isValidHttpUrl(imgRaw) && !/logo/i.test(imgRaw)
          ? imgRaw.trim()
          : (pageBanner || (isValidHttpUrl(imgRaw) ? imgRaw.trim() : ""));

        results.push({
          name,
          description: desc,
          industry: classifyIndustry(`${name} ${desc}`),
          banner_url: resolvedImg,
          start_date: startDate,
          end_date: endDate,
          timezone: "Asia/Kolkata",
          venue_name: venueName,
          address,
          city,
          state,
          country: "India",
          latitude: coord?.lat ?? null,
          longitude: coord?.lng ?? null,
          organiser_name: decodeHtml(String(org?.name ?? defaults?.organiserName ?? "")),
          organiser_website: isValidHttpUrl(org?.url) ? org.url.trim() : "",
          official_website: isValidHttpUrl(item.url) ? item.url.trim() : sourceUrl,
          source_url: sourceUrl,
          source_id: defaults?.sourceId ?? null,
          verification_status: "verified",
          is_published: true,
          last_verified_at: nowIso,
        });
      }
    } catch {
      // Ignore malformed third-party JSON-LD blocks
    }
  }
  return results;
}

/**
 * Fetches structured schema.org/Event records from a website URL.
 * If the root/calendar page has no JSON-LD items directly, follows up to 8
 * same-origin event sub-links (e.g. HITEX `/events/<slug>/index.html`).
 */
async function syncFromSingleWebsite(source: ExpoSourceRow) {
  const resp = await fetch(source.url, {
    headers: { "User-Agent": "ScanX-IndiaExpoSync/1.0" },
    redirect: "follow",
    signal: AbortSignal.timeout(12000),
  });
  if (!resp.ok) {
    return {
      ok: false,
      status: "unreachable",
      message: `HTTP ${resp.status}`,
      records: [] as Array<Record<string, unknown>>,
    };
  }

  const html = await resp.text();
  let records = extractSchemaOrgEvents(html, source.url, {
    sourceId: source.id,
    city: source.city,
    state: source.state,
  });

  if (!/eventbrite\.|allevents\.|indiaexpomart\.com\/events|^https?:\/\/(?:www\.)?sgcci\.in\/?$/i.test(source.url)) {
    const cutoffIso = new Date(Date.now() - 7 * 24 * 60 * 60 * 1000).toISOString().slice(0, 10);
    const htmlInfo = extractPrimaryDatesFromHtml(html, cutoffIso) ?? extractPrimaryDatesFromHtml(html, null);
    if (htmlInfo && htmlInfo.title && !NON_B2B_FILTER.test(`${htmlInfo.title} ${source.url}`)) {
      const jsonLdOlder = records.length === 1 && htmlInfo.pageYear !== null && Number(String(records[0].start_date).slice(0, 4)) < htmlInfo.pageYear;
      if (jsonLdOlder) {
        records[0].start_date = htmlInfo.start;
        records[0].end_date = htmlInfo.end;
      } else if (records.length === 0) {
        const pageBanner = extractBannerFromHtml(html, source.url);
        const city = inferCityFromContext(source.city, htmlInfo.title, htmlInfo.description, source.url);
        const coord = CITY_COORDS[city.toLowerCase()];
        records.push({
          name: htmlInfo.title,
          description: htmlInfo.description,
          industry: classifyIndustry(`${htmlInfo.title} ${htmlInfo.description}`),
          banner_url: pageBanner,
          start_date: htmlInfo.start,
          end_date: htmlInfo.end,
          timezone: "Asia/Kolkata",
          venue_name: "",
          address: "",
          city,
          state: source.state || coord?.state || "",
          country: "India",
          latitude: coord?.lat ?? null,
          longitude: coord?.lng ?? null,
          organiser_name: "",
          organiser_website: source.url,
          official_website: source.url,
          source_url: source.url,
          source_id: source.id,
          verification_status: "verified",
          is_published: source.is_active,
          last_verified_at: new Date().toISOString(),
        });
      }
    }
  }

  // Follow same-host `/events/...` or `/expo/...` sub-pages if calendar page had no direct JSON-LD
  if (records.length === 0) {
    const baseHost = new URL(source.url).host.replace(/^www\./, "");
    const candidateLinks = [...new Set(
      [...html.matchAll(/href=["']([^"'#?]+)["']/gi)]
        .map((m) => {
          try {
            return new URL(m[1], source.url).href;
          } catch {
            return "";
          }
        })
        .filter((u) => {
          if (!u) return false;
          try {
            const parsed = new URL(u);
            const h = parsed.host.replace(/^www\./, "");
            return (
              h === baseHost &&
              u !== source.url &&
              /\/(events?|expos?|exhibitions?|fairs?)\/[^/]+/i.test(parsed.pathname) &&
              !/\/(upcoming|past|archive)\.?/i.test(parsed.pathname)
            );
          } catch {
            return false;
          }
        }),
    )].slice(0, 8);

    if (candidateLinks.length > 0) {
      const subResults = await Promise.allSettled(
        candidateLinks.map(async (subUrl) => {
          const sr = await fetch(subUrl, {
            headers: { "User-Agent": "ScanX-IndiaExpoSync/1.0" },
            signal: AbortSignal.timeout(8000),
          });
          if (!sr.ok) return [];
          return extractSchemaOrgEvents(await sr.text(), subUrl, {
            sourceId: source.id,
            city: source.city,
            state: source.state,
          });
        }),
      );
      for (const r of subResults) {
        if (r.status === "fulfilled") records.push(...r.value);
      }
    }
  }

  return {
    ok: true,
    status: records.length > 0 ? "synced" : "reachable",
    message: records.length > 0
      ? `Synced ${records.length} event(s)`
      : "Site reachable (no schema.org/Event items published yet)",
    records,
  };
}

async function syncSourcesList(adminClient: SupabaseClient, sources: ExpoSourceRow[], serpApiKey: string, includeSerp: boolean) {
  const collected: Array<Record<string, unknown>> = [];
  const nowIso = new Date().toISOString();

  for (const source of sources) {
    try {
      const res = await syncFromSingleWebsite(source);
      collected.push(...res.records);
      await adminClient
        .from("expo_sources")
        .update({
          last_synced_at: nowIso,
          last_sync_status: res.status,
          last_sync_message: res.message,
          last_synced_count: res.records.length,
        })
        .eq("id", source.id);
    } catch (e) {
      await adminClient
        .from("expo_sources")
        .update({
          last_synced_at: nowIso,
          last_sync_status: "unreachable",
          last_sync_message: String(e).slice(0, 180),
          last_synced_count: 0,
        })
        .eq("id", source.id);
    }
  }

  if (includeSerp && serpApiKey) {
    const cities = ["Ahmedabad", "Mumbai", "New Delhi", "Bengaluru", "Surat", "Hyderabad"];
    const year = new Date().getFullYear();

    for (const city of cities) {
      try {
        const params = new URLSearchParams({
          engine: "google_events",
          q: `business expo trade fair industrial exhibition in ${city} India`,
          hl: "en",
          gl: "in",
          api_key: serpApiKey,
        });
        const sr = await fetch(`https://serpapi.com/search.json?${params}`, {
          signal: AbortSignal.timeout(10000),
        });
        if (!sr.ok) continue;
        const json = await sr.json();
        for (const ev of (json.events_results ?? [])) {
          const title = decodeHtml(String(ev.title ?? ""));
          const startRaw = String(ev?.date?.start_date ?? "").trim();
          const startIso = toIsoDate(`${startRaw}, ${year}`) ?? toIsoDate(startRaw);
          if (!title || !startIso || NON_B2B_FILTER.test(title)) continue;

          const link = isValidHttpUrl(ev.link) ? ev.link : "";
          const addrList = Array.isArray(ev.address) ? ev.address : [];
          const coord = CITY_COORDS[city.toLowerCase()];
          const desc = decodeHtml(String(ev.description ?? ""));

          collected.push({
            name: title,
            description: desc,
            industry: classifyIndustry(`${title} ${desc}`),
            banner_url: isValidHttpUrl(ev.thumbnail) ? ev.thumbnail : "",
            start_date: startIso,
            end_date: startIso,
            timezone: "Asia/Kolkata",
            venue_name: decodeHtml(String(ev?.venue?.name ?? addrList[0] ?? "")),
            address: decodeHtml(addrList.join(", ")),
            city,
            state: coord?.state ?? "",
            country: "India",
            latitude: coord?.lat ?? null,
            longitude: coord?.lng ?? null,
            official_website: link,
            source_url: link,
            verification_status: link ? "verified" : "pending",
            is_published: true,
            last_verified_at: nowIso,
          });
        }
      } catch (e) {
        console.warn(`[SerpApi ${city} failed]:`, e);
      }
    }
  }

  const uniqueMap = new Map<string, Record<string, unknown>>();
  for (const row of collected) {
    const key = `${String(row.name).toLowerCase()}::${row.start_date}::${String(row.city).toLowerCase()}`;
    if (!uniqueMap.has(key)) {
      uniqueMap.set(key, row);
    }
  }
  const unique = [...uniqueMap.values()];

  if (unique.length > 0) {
    const { error: upsertErr } = await adminClient
      .from("expos")
      .upsert(unique, { onConflict: "name,start_date,city" });
    if (upsertErr) throw new Error(upsertErr.message);
  }
  return unique.length;
}

serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    const serpApiKey = Deno.env.get("SERPAPI_API_KEY") ?? "";
    const authHeader = req.headers.get("Authorization") ?? "";

    const userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authHeader } },
    });

    const { data: userRes, error: authErr } = await userClient.auth.getUser();
    if (authErr || !userRes?.user) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const body = await req.json().catch(() => ({}));
    const action = typeof body?.action === "string" ? body.action : "verify_url";

    // Mode A: Automatic Live Sync from all ACTIVE Admin-configured `expo_sources`
    if (action === "auto_sync_india" || action === "sync_single_source") {
      if (!serviceRoleKey) {
        return new Response(JSON.stringify({ error: "Missing service role configuration." }), {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      const adminClient = createClient(supabaseUrl, serviceRoleKey);
      const force = body?.force === true || action === "sync_single_source";

      if (force) {
        const { data: isAdmin } = await userClient.rpc("is_admin");
        if (!isAdmin) {
          return new Response(JSON.stringify({ error: "Administrator privileges required." }), {
            status: 403,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          });
        }
      } else {
        const { data: latest } = await adminClient
          .from("expos")
          .select("last_verified_at")
          .eq("country", "India")
          .order("last_verified_at", { ascending: false, nullsFirst: false })
          .limit(1)
          .maybeSingle();

        const lastMs = latest?.last_verified_at ? Date.parse(String(latest.last_verified_at)) : 0;
        const ageHours = (Date.now() - lastMs) / (1000 * 60 * 60);
        if (lastMs > 0 && ageHours < AUTO_SYNC_COOLDOWN_HOURS) {
          return new Response(
            JSON.stringify({
              synced: 0,
              skipped: true,
              reason: "fresh",
              next_sync_in_hours: Number((AUTO_SYNC_COOLDOWN_HOURS - ageHours).toFixed(1)),
            }),
            { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
          );
        }
      }

      let sourceQuery = adminClient
        .from("expo_sources")
        .select("id, name, url, city, state, is_active");

      if (action === "sync_single_source" && typeof body?.source_id === "string") {
        sourceQuery = sourceQuery.eq("id", body.source_id);
      } else {
        sourceQuery = sourceQuery.eq("is_active", true);
      }

      const { data: activeSources, error: srcErr } = await sourceQuery;
      if (srcErr) {
        return new Response(JSON.stringify({ error: srcErr.message }), {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      const count = await syncSourcesList(
        adminClient,
        (activeSources ?? []) as ExpoSourceRow[],
        serpApiKey,
        action === "auto_sync_india",
      );

      return new Response(
        JSON.stringify({
          synced: count,
          skipped: false,
          sources_checked: (activeSources ?? []).length,
          last_verified_at: new Date().toISOString(),
        }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    // Mode B: Single Official Event URL Verification (Admin form helper)
    const { data: isAdmin } = await userClient.rpc("is_admin");
    if (!isAdmin) {
      return new Response(JSON.stringify({ error: "Administrator privileges required." }), {
        status: 403,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const url = body?.url;
    if (!isValidHttpUrl(url)) {
      return new Response(JSON.stringify({ error: "Provide a valid https:// official event URL." }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const resp = await fetch(url, {
      headers: { "User-Agent": "ScanX-ExpoVerifier/1.0" },
      redirect: "follow",
    });
    if (!resp.ok) {
      return new Response(
        JSON.stringify({ error: `Official site returned HTTP ${resp.status}. Please enter details manually.` }),
        { status: 422, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const html = await resp.text();
    const extractedList = extractSchemaOrgEvents(html, url);
    if (extractedList.length === 0) {
      return new Response(
        JSON.stringify({
          verified_reachable: true,
          extracted: null,
          message: "Site is reachable, but no structured schema.org/Event metadata was published on this page.",
        }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    return new Response(
      JSON.stringify({
        verified_reachable: true,
        extracted: extractedList[0],
        last_verified_at: new Date().toISOString(),
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
