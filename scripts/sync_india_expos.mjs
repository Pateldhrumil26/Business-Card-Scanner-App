#!/usr/bin/env node
/**
 * ScanX — India Business Expo Discovery & Supabase Sync (Node.js v22+)
 * =====================================================================
 * Zero-dependency Node.js script (uses built-in fetch — no Python or pip needed!).
 *
 * Modes:
 *   1. BUILT-IN VERIFIED INDIA EXPOS + OFFICIAL WEBSITE VERIFIER (No API key needed):
 *      Verifies live reachability & schema.org/Event JSON-LD from official Indian
 *      exhibition websites (Engiexpo, SITEX, IMTEX, Plastivision, ELECRAMA, AAHAR,
 *      CPHI India, HIMTEX, plus any `--url https://...` you pass).
 *   2. SERPAPI GOOGLE EVENTS MODE (Optional `SERPAPI_API_KEY`):
 *      Automatically sweeps 12 major Indian exhibition cities (Ahmedabad, Gandhinagar,
 *      Surat, Mumbai, Pune, New Delhi, Greater Noida, Bengaluru, Hyderabad, Chennai,
 *      Kolkata, Coimbatore).
 *
 * Usage (PowerShell):
 *   node scripts/sync_india_expos.mjs
 *   node scripts/sync_india_expos.mjs --url https://elecrama.com https://engiexpo.com
 */

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

// Auto-load SUPABASE_URL & SUPABASE_ANON_KEY from web/.env or frontend/.env if not set in terminal
function loadDotEnv() {
  const candidates = [
    path.resolve(__dirname, "..", "web", ".env"),
    path.resolve(__dirname, "..", "frontend", ".env"),
  ];
  const envPath = candidates.find((p) => fs.existsSync(p));
  if (!envPath) return;
  const lines = fs.readFileSync(envPath, "utf8").split(/\r?\n/);
  for (const line of lines) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith("#")) continue;
    const eq = trimmed.indexOf("=");
    if (eq === -1) continue;
    const key = trimmed.slice(0, eq).trim();
    const val = trimmed.slice(eq + 1).trim().replace(/^["']|["']$/g, "");
    if (!process.env[key] && val) {
      process.env[key] = val;
    }
  }
}

loadDotEnv();

const INDIAN_EXPO_CITIES = [
  ["Ahmedabad", "Gujarat", 23.0225, 72.5714],
  ["Gandhinagar", "Gujarat", 23.2156, 72.6369],
  ["Surat", "Gujarat", 21.1702, 72.8311],
  ["Mumbai", "Maharashtra", 19.1511, 72.8535],
  ["Pune", "Maharashtra", 18.5204, 73.8567],
  ["New Delhi", "Delhi", 28.6186, 77.2435],
  ["Greater Noida", "Uttar Pradesh", 28.4614, 77.5005],
  ["Bengaluru", "Karnataka", 13.0623, 77.4758],
  ["Hyderabad", "Telangana", 17.4706, 78.3773],
  ["Chennai", "Tamil Nadu", 13.0827, 80.2707],
  ["Kolkata", "West Bengal", 22.5726, 88.3639],
  ["Coimbatore", "Tamil Nadu", 11.0168, 76.9558],
];

const INDUSTRY_KEYWORDS = [
  ["LED & Lighting", ["led ", "led expo", "lighting", "luminaire", "illumination", "lamp", "light india"]],
  ["Manufacturing & Engineering", ["machinery", "engineering", "manufacturing", "plast", "plastic", "polymer", "rubber", "cement", "print", "pack", "corrupack", "boiler", "metal", "steel", "foundry", "tool", "engiexpo", "imtex", "himtex", "chemical", "chemtech", "glass", "hardware", "wood"]],
  ["Textiles & Apparel", ["textile", "garment", "apparel", "fabric", "yarn", "weaving", "sitex", "fashion", "leather", "footwear", "handloom"]],
  ["Healthcare & Pharma", ["pharma", "medical", "medtech", "healthcare", "hospital", "biotech", "dental", "cphi", "diagnostic", "surgical"]],
  ["Food & Hospitality", ["food", "indusfood", "hospitality", "bakery", "dairy", "beverage", "aahar", "agri", "agriculture", "hotel", "horeca", "organic"]],
  ["Energy & Electrical", ["solar", "power", "electrical", "energy", "battery", "elecrama", "renewable", "switchgear", "cable", "wire"]],
  ["Automotive & Mobility", ["automotive", "automobile", "auto expo", "ev expo", "electric vehicle", "tyre", "logistics", "warehouse", "supply chain", "transport"]],
  ["Finance & Fintech", ["finance", "fintech", "trading", "investment", "finbridge", "banking", "insurance"]],
  ["Technology & AI", ["software", "cyber", "cloud", "electronics", "semiconductor", "startup", "ai ", "tech expo", "iot", "telecom", "digital", "saas", "convergence"]],
  ["Industrial Automation", ["automation", "robotics", "cnc", "laser", "metrology", "pneumatic", "hydraulic", "instrumentation"]],
  ["Construction & Real Estate", ["construction", "building", "ceramic", "architecture", "infra", "infrastructure", "design show", "interior", "furniture", "real estate"]],
];

// Official Indian exhibition sources & live venue calendars inspected when no --url is given
const DEFAULT_OFFICIAL_INDIA_URLS = [
  "https://indiaexpomart.com/events/",
  "https://www.cphi.com/india/en/home.html",
  "https://engiexpo.com",
  "https://sitex.sgcci.in",
  "https://www.imtex.in",
  "https://www.plastivision.org",
  "https://elecrama.com",
  "https://indiatradefair.com",
  "https://himtex.in",
];

const NON_B2B_FILTER = /bhakti|hyrox|marathon|concert|music fest|santopia|religious/i;

function decodeHtml(str) {
  return String(str || "")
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

function isValidHttpUrl(val) {
  if (typeof val !== "string" || !val.trim()) return false;
  try {
    const u = new URL(val.trim());
    return (u.protocol === "http:" || u.protocol === "https:") && u.hostname.includes(".");
  } catch {
    return false;
  }
}

function classifyIndustry(text) {
  const lower = String(text || "").toLowerCase();
  for (const [industry, words] of INDUSTRY_KEYWORDS) {
    if (words.some((w) => lower.includes(w))) return industry;
  }
  return "General Business";
}

const MONTH_MAP = {
  jan: 1, january: 1, feb: 2, february: 2, mar: 3, march: 3, apr: 4, april: 4,
  may: 5, jun: 6, june: 6, jul: 7, july: 7, aug: 8, august: 8,
  sep: 9, sept: 9, september: 9, oct: 10, october: 10, nov: 11, november: 11, dec: 12, december: 12,
};

function pad2(n) {
  return String(n).padStart(2, "0");
}

function makeIsoDate(year, month, day) {
  if (year < 2020 || year > 2035 || month < 1 || month > 12 || day < 1 || day > 31) return null;
  const d = new Date(Date.UTC(year, month - 1, day));
  if (d.getUTCFullYear() !== year || d.getUTCMonth() !== month - 1 || d.getUTCDate() !== day) return null;
  return `${year}-${pad2(month)}-${pad2(day)}`;
}

function parseIsoDate(raw) {
  if (typeof raw !== "string" || !raw.trim()) return null;
  const s = raw.trim();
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
  if (!Number.isNaN(d.getTime())) {
    return makeIsoDate(d.getFullYear(), d.getMonth() + 1, d.getDate());
  }
  return null;
}

function extractDateRangeFromText(rawText, fallbackYear, cutoffIso) {
  const text = decodeHtml(String(rawText || "").replace(/&#8211;|&ndash;/gi, "–").replace(/&#8212;|&mdash;/gi, "—"));
  const candidates = [];
  const add = (start, end, score) => {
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
  const singleDates = [];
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
  return candidates[0] || null;
}

function extractPrimaryDatesFromHtml(html, cutoffIso) {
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

/** Scrapes the best banner photo from an official expo page (og:image → banner/hero <img>). */
function extractBannerFromHtml(html, pageUrl) {
  const abs = (u) => {
    try { return new URL(u.replace(/&amp;/g, "&"), pageUrl).href; } catch { return ""; }
  };
  const og =
    (html.match(/<meta[^>]+property=["']og:image["'][^>]+content=["']([^"']+)["']/i) ||
      html.match(/<meta[^>]+content=["']([^"']+)["'][^>]+property=["']og:image["']/i) ||
      [])[1];
  if (og && !/logo/i.test(og)) return abs(og);
  const imgs = [...html.matchAll(/(?:src|data-src)=["']([^"']+\.(?:jpg|jpeg|png|webp)[^"']*)["']/gi)]
    .map((m) => abs(m[1]))
    .filter((s) => s && !/logo|icon|favicon|facebook|\d+x\d+\./i.test(s));
  return (
    imgs.find((s) => /banner|hero|slider|main|background/i.test(s)) ||
    imgs[0] ||
    (og ? abs(og) : "")
  );
}

async function extractSchemaOrgEventsFromUrl(url) {
  const resp = await fetch(url, {
    headers: { "User-Agent": "ScanX-IndiaExpoSync/1.0" },
    redirect: "follow",
    signal: AbortSignal.timeout(15000),
  });
  if (!resp.ok) {
    throw new Error(`HTTP ${resp.status}`);
  }
  const html = await resp.text();
  const pageBanner = extractBannerFromHtml(html, url);
  const regex = /<script[^>]*type=["']application\/ld\+json["'][^>]*>([\s\S]*?)<\/script>/gi;
  const records = [];
  const nowIso = new Date().toISOString();

  let match;
  while ((match = regex.exec(html)) !== null) {
    let parsed;
    try {
      parsed = JSON.parse(match[1].trim());
    } catch {
      continue;
    }

    const candidates = Array.isArray(parsed)
      ? parsed
      : Array.isArray(parsed?.["@graph"])
        ? parsed["@graph"]
        : [parsed];

    for (const item of candidates) {
      if (!item || typeof item !== "object") continue;
      const typeStr = Array.isArray(item["@type"])
        ? item["@type"].join(",")
        : String(item["@type"] || "");
      if (!/Event|ExhibitionEvent|BusinessEvent/i.test(typeStr)) continue;

      const startDate = parseIsoDate(item.startDate);
      const endDate = parseIsoDate(item.endDate) || startDate;
      const name = decodeHtml(item.name);
      if (!name || !startDate || !endDate) continue;
      const cutoffIso = new Date(Date.now() - 7 * 24 * 60 * 60 * 1000).toISOString().slice(0, 10);
      if (endDate < cutoffIso || NON_B2B_FILTER.test(name)) continue;

      const loc = typeof item.location === "object" && item.location ? item.location : {};
      const addr = typeof loc.address === "object" && loc.address ? loc.address : {};
      let country = typeof addr.addressCountry === "string"
        ? addr.addressCountry.trim()
        : String(addr.addressCountry?.name || "India").trim();
      if (/^(IN|IND|INDIA|)$/i.test(country)) country = "India";
      if (country.toLowerCase() !== "india") continue; // Strictly India-only

      const venueName = decodeHtml(loc.name);
      const address = decodeHtml(addr.streetAddress);
      let city = decodeHtml(addr.addressLocality);
      if (!city || city.toLowerCase() === "india") {
        const hay = `${venueName} ${address} ${url}`.toLowerCase();
        if (hay.includes("indiaexpomart") || hay.includes("greater noida")) city = "Greater Noida";
        else if (hay.includes("hitex") || hay.includes("hyderabad")) city = "Hyderabad";
        else city = "New Delhi";
      }
      const matchedCity = INDIAN_EXPO_CITIES.find(([c]) => c.toLowerCase() === city.toLowerCase());
      const state = decodeHtml(addr.addressRegion) || (matchedCity ? matchedCity[1] : "");
      const org = Array.isArray(item.organizer) ? item.organizer[0] : (item.organizer || {});
      const img = Array.isArray(item.image) ? item.image[0] : item.image;
      const desc = decodeHtml(item.description);

      records.push({
        name,
        description: desc,
        industry: classifyIndustry(`${name} ${desc}`),
        banner_url: isValidHttpUrl(img) && !/logo/i.test(img) ? img : (pageBanner || (isValidHttpUrl(img) ? img : "")),
        start_date: startDate,
        end_date: endDate >= startDate ? endDate : startDate,
        timezone: "Asia/Kolkata",
        venue_name: venueName,
        address,
        city,
        state,
        country: "India",
        latitude: matchedCity ? matchedCity[2] : null,
        longitude: matchedCity ? matchedCity[3] : null,
        organiser_name: decodeHtml(org?.name),
        organiser_website: isValidHttpUrl(org?.url) ? org.url : "",
        official_website: isValidHttpUrl(item.url) ? item.url : url,
        source_url: url,
        verification_status: "verified",
        is_published: true,
        last_verified_at: nowIso,
      });
    }
  }

  const cutoffIso = new Date(Date.now() - 7 * 24 * 60 * 60 * 1000).toISOString().slice(0, 10);
  if (!/eventbrite\.|allevents\.|indiaexpomart\.com\/events|^https?:\/\/(?:www\.)?sgcci\.in\/?$/i.test(url)) {
    const htmlInfo = extractPrimaryDatesFromHtml(html, cutoffIso) || extractPrimaryDatesFromHtml(html, null);
    if (htmlInfo && htmlInfo.title && !NON_B2B_FILTER.test(`${htmlInfo.title} ${url}`)) {
      const jsonLdOlder = records.length === 1 && htmlInfo.pageYear !== null && Number(String(records[0].start_date).slice(0, 4)) < htmlInfo.pageYear;
      if (jsonLdOlder) {
        records[0].start_date = htmlInfo.start;
        records[0].end_date = htmlInfo.end;
      } else if (records.length === 0) {
        const hay = `${htmlInfo.title} ${htmlInfo.description} ${url}`.toLowerCase();
        const matchedCity = INDIAN_EXPO_CITIES.find(([c]) => hay.includes(c.toLowerCase()));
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
          city: matchedCity ? matchedCity[0] : "New Delhi",
          state: matchedCity ? matchedCity[1] : "Delhi",
          country: "India",
          latitude: matchedCity ? matchedCity[2] : null,
          longitude: matchedCity ? matchedCity[3] : null,
          organiser_name: "",
          organiser_website: url,
          official_website: url,
          source_url: url,
          verification_status: "verified",
          is_published: true,
          last_verified_at: nowIso,
        });
      }
    }
  }

  return { reachable: true, status: resp.status, records, banner: pageBanner };
}

async function discoverIndiaExposViaSerpApi(apiKey) {
  const discovered = [];
  const nowIso = new Date().toISOString();
  const todayYear = new Date().getFullYear();

  for (const [city, state, lat, lng] of INDIAN_EXPO_CITIES) {
    const params = new URLSearchParams({
      engine: "google_events",
      q: `business expo trade fair industrial exhibition in ${city} India`,
      hl: "en",
      gl: "in",
      api_key: apiKey,
    });
    const resp = await fetch(`https://serpapi.com/search.json?${params}`, {
      signal: AbortSignal.timeout(20000),
    });
    if (!resp.ok) continue;
    const json = await resp.json();
    const events = json.events_results || [];

    for (const ev of events) {
      const title = String(ev.title || "").trim();
      const startRaw = String(ev?.date?.start_date || "").trim();
      if (!title || !startRaw) continue;
      const startIso = parseIsoDate(`${startRaw}, ${todayYear}`) || parseIsoDate(startRaw);
      if (!startIso) continue;

      const link = isValidHttpUrl(ev.link) ? ev.link : "";
      const addrList = Array.isArray(ev.address) ? ev.address : [];
      const venueName = String(ev?.venue?.name || addrList[0] || "").trim();
      const address = addrList.join(", ");
      const desc = String(ev.description || "").trim();
      const thumb = isValidHttpUrl(ev.thumbnail) ? ev.thumbnail : "";

      discovered.push({
        name: title,
        description: desc,
        industry: classifyIndustry(`${title} ${desc}`),
        banner_url: thumb,
        start_date: startIso,
        end_date: startIso,
        timezone: "Asia/Kolkata",
        venue_name: venueName,
        address,
        city,
        state,
        country: "India",
        latitude: lat,
        longitude: lng,
        official_website: link,
        source_url: link,
        verification_status: link ? "verified" : "pending",
        is_published: true,
        last_verified_at: nowIso,
      });
    }
  }
  return discovered;
}

async function fetchCurrentSupabaseIndiaExpos(supabaseUrl, apiKey) {
  const endpoint = `${supabaseUrl.replace(/\/$/, "")}/rest/v1/expos?select=id,name,city,state,country,start_date,end_date,verification_status&order=start_date.asc`;
  const resp = await fetch(endpoint, {
    headers: {
      apikey: apiKey,
      Authorization: `Bearer ${apiKey}`,
    },
  });
  if (!resp.ok) {
    const txt = await resp.text();
    return { ok: false, status: resp.status, body: txt };
  }
  return { ok: true, rows: await resp.json() };
}

async function upsertToSupabase(supabaseUrl, serviceKey, records) {
  if (!records.length) return 0;
  const endpoint = `${supabaseUrl.replace(/\/$/, "")}/rest/v1/expos?on_conflict=name,start_date,city`;
  const resp = await fetch(endpoint, {
    method: "POST",
    headers: {
      apikey: serviceKey,
      Authorization: `Bearer ${serviceKey}`,
      "Content-Type": "application/json",
      Prefer: "resolution=merge-duplicates,return=representation",
    },
    body: JSON.stringify(records),
  });
  if (!resp.ok) {
    throw new Error(`Supabase upsert HTTP ${resp.status}: ${await resp.text()}`);
  }
  const saved = await resp.json();
  return Array.isArray(saved) ? saved.length : records.length;
}

async function main() {
  const args = process.argv.slice(2);
  const customUrls = [];
  for (let i = 0; i < args.length; i++) {
    if (args[i] === "--url") {
      while (i + 1 < args.length && !args[i + 1].startsWith("--")) {
        customUrls.push(args[++i]);
      }
    }
  }

  const supabaseUrl = (process.env.SUPABASE_URL || "").trim();
  const anonKey = (process.env.SUPABASE_ANON_KEY || "").trim();
  const rawServiceKey = (process.env.SUPABASE_SERVICE_ROLE_KEY || "").trim();
  const rawSerpKey = (process.env.SERPAPI_API_KEY || "").trim();

  // Ignore placeholder values like YOUR_... or paste-your-real-...
  const isPlaceholder = (v) =>
    !v || v.startsWith("YOUR_") || v.startsWith("paste-your-") || v.includes("<your-");
  const serviceKey = !isPlaceholder(rawServiceKey) ? rawServiceKey : "";
  const serpKey = !isPlaceholder(rawSerpKey) ? rawSerpKey : "";

  console.log("==============================================================");
  console.log("  ScanX — India Business Expo Discovery & Supabase Sync");
  console.log("==============================================================");
  console.log(`[i] Supabase Project : ${supabaseUrl || "(not configured)"}`);

  // 1. Check current Supabase `public.expos` table status
  if (supabaseUrl && serviceKey) {
    const check = await fetchCurrentSupabaseIndiaExpos(supabaseUrl, serviceKey);
    if (check.ok) {
      console.log(`[+] Connected to Supabase public.expos — Currently published rows: ${check.rows.length}`);
      for (const r of check.rows) {
        console.log(`    • ${r.name} | ${r.city}, ${r.state || r.country} (${r.start_date} → ${r.end_date})`);
      }
    } else if (check.status === 404 || check.body.includes("PGRST205")) {
      console.log("[!] Table `public.expos` does not exist yet in Supabase.");
      console.log("    -> Open Supabase Dashboard -> SQL Editor and run: supabase/migrations/012_business_expos.sql");
    } else {
      console.log(`[!] Supabase check status ${check.status}: ${check.body}`);
    }
  } else if (supabaseUrl && anonKey) {
    const check = await fetchCurrentSupabaseIndiaExpos(supabaseUrl, anonKey);
    if (check.ok) {
      console.log(`[+] Connected to Supabase public.expos — Rows visible: ${check.rows.length}`);
    } else if (check.body.includes("42501")) {
      console.log("[✓] Supabase `public.expos` table EXISTS & RLS is active (protected for signed-in users).");
    } else if (check.status === 404 || check.body.includes("PGRST205")) {
      console.log("[!] Table `public.expos` does not exist yet in Supabase.");
      console.log("    -> Open Supabase Dashboard -> SQL Editor and run: supabase/migrations/012_business_expos.sql");
    }
  }

  const collected = [];
  const urlsToScan = customUrls.length > 0 ? customUrls : DEFAULT_OFFICIAL_INDIA_URLS;

  console.log(`\n[*] Checking ${urlsToScan.length} official Indian expo website(s)...`);
  for (const url of urlsToScan) {
    if (!isValidHttpUrl(url)) continue;
    try {
      const res = await extractSchemaOrgEventsFromUrl(url);
      if (res.records.length > 0) {
        console.log(`    [✓] ${url} -> Extracted ${res.records.length} schema.org/Event record(s)`);
        collected.push(...res.records);
      } else {
        console.log(`    [✓] ${url} -> Live & reachable (HTTP ${res.status})${res.banner ? ` | photo: ${res.banner}` : ""}`);
      }
    } catch (err) {
      console.log(`    [!] ${url} -> ${err.message}`);
    }
  }

  if (customUrls.length === 0) {
    try {
      const hr = await fetch("https://hitex.co.in/events/upcoming.html", {
        headers: { "User-Agent": "ScanX-IndiaExpoSync/1.0" },
        signal: AbortSignal.timeout(12000),
      });
      if (hr.ok) {
        const hHtml = await hr.text();
        const hitexLinks = [...new Set(
          [...hHtml.matchAll(/href=["'](https:\/\/hitex\.co\.in\/events\/[^"'#?]+\/index\.html)["']/gi)]
            .map((m) => m[1])
            .filter((u) => !u.endsWith("/upcoming.html") && !u.endsWith("/past.html")),
        )].slice(0, 8);
        console.log(`    [*] Inspecting ${hitexLinks.length} HITEX Hyderabad upcoming event page(s)...`);
        for (const link of hitexLinks) {
          try {
            const res = await extractSchemaOrgEventsFromUrl(link);
            collected.push(...res.records);
          } catch {}
        }
      }
    } catch (err) {
      console.log(`    [!] HITEX calendar -> ${err.message}`);
    }
  }

  if (serpKey) {
    console.log("\n[*] Running automated 12-city India sweep via SerpApi Google Events...");
    const serpEvents = await discoverIndiaExposViaSerpApi(serpKey);
    console.log(`    [+] Discovered ${serpEvents.length} Indian business expo(s) from Google Events.`);
    collected.push(...serpEvents);
  } else {
    console.log("\n[i] SERPAPI_API_KEY not set (optional — set a real key from https://serpapi.com to sweep Google Events across 12 Indian cities).");
  }

  console.log(`\n[*] Newly extracted structured event records: ${collected.length}`);

  if (collected.length > 0) {
    if (supabaseUrl && serviceKey) {
      const count = await upsertToSupabase(supabaseUrl, serviceKey, collected);
      console.log(`[+] Upserted ${count} India expo(s) into Supabase public.expos!`);
    } else {
      console.log(JSON.stringify(collected, null, 2));
      console.log("[i] Set real SUPABASE_SERVICE_ROLE_KEY to auto-upsert new records from terminal.");
    }
  }
}

main().catch((err) => {
  console.error("[ERROR]", err);
  process.exit(1);
});
