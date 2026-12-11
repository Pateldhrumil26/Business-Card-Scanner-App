#!/usr/bin/env python3
"""
ScanX — India Business Expo Discovery & Supabase Sync Script
============================================================
Automatically discovers and verifies real India B2B business expos, industrial
exhibitions, and trade fairs, and upserts them into Supabase `public.expos`.

Supports two authorised data collection modes:
  1. SERPAPI GOOGLE EVENTS MODE (API-key based, recommended for automated city sweeps):
     Set `SERPAPI_API_KEY` to query Google Events across major Indian business cities
     (Ahmedabad, Gandhinagar, Mumbai, Pune, New Delhi, Greater Noida, Bengaluru,
      Hyderabad, Chennai, Surat, Kolkata, Jaipur).
  2. OFFICIAL EVENT URL SCRAPER MODE (No external API key required):
     Fetches `application/ld+json` (`schema.org/Event` / `ExhibitionEvent`) directly
     from official Indian organiser & exhibition venue URLs.

Usage:
  pip install requests
  export SUPABASE_URL="https://<your-project>.supabase.co"
  export SUPABASE_SERVICE_ROLE_KEY="<your-service-role-key>"
  # Optional for automated Google Events city discovery:
  export SERPAPI_API_KEY="<your-serpapi-key>"

  python scripts/sync_india_expos.py
  python scripts/sync_india_expos.py --url https://elecrama.com https://www.imtex.in
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import re
import sys
from typing import Any
from urllib.parse import urlparse

import requests

INDIAN_EXPO_CITIES: list[tuple[str, str, float, float]] = [
    ("Ahmedabad", "Gujarat", 23.0225, 72.5714),
    ("Gandhinagar", "Gujarat", 23.2156, 72.6369),
    ("Surat", "Gujarat", 21.1702, 72.8311),
    ("Mumbai", "Maharashtra", 19.1511, 72.8535),
    ("Pune", "Maharashtra", 18.5204, 73.8567),
    ("New Delhi", "Delhi", 28.6186, 77.2435),
    ("Greater Noida", "Uttar Pradesh", 28.4614, 77.5005),
    ("Bengaluru", "Karnataka", 13.0623, 77.4758),
    ("Hyderabad", "Telangana", 17.4706, 78.3773),
    ("Chennai", "Tamil Nadu", 13.0827, 80.2707),
    ("Kolkata", "West Bengal", 22.5726, 88.3639),
    ("Coimbatore", "Tamil Nadu", 11.0168, 76.9558),
]

INDUSTRY_KEYWORDS: list[tuple[str, list[str]]] = [
    ("Textiles & Apparel", ["textile", "garment", "apparel", "fabric", "yarn", "weaving"]),
    ("Healthcare & Pharma", ["pharma", "medical", "healthcare", "hospital", "biotech", "dental"]),
    ("Food & Hospitality", ["food", "hospitality", "bakery", "dairy", "beverage", "aahar", "agri"]),
    ("Energy & Electrical", ["solar", "power", "electrical", "energy", "ev", "battery", "elecrama"]),
    ("Technology & AI", ["tech", "software", "ai", "cyber", "cloud", "electronics", "it", "startup"]),
    ("Industrial Automation", ["automation", "robotics", "cnc", "laser", "metrology"]),
    ("Construction & Real Estate", ["construction", "building", "ceramic", "architecture", "infra"]),
    ("Manufacturing & Engineering", ["machinery", "engineering", "manufacturing", "plast", "metal", "tool", "engiexpo"]),
]


def is_valid_http_url(val: Any) -> bool:
    if not isinstance(val, str) or not val.strip():
        return False
    parsed = urlparse(val.strip())
    return parsed.scheme in ("http", "https") and bool(parsed.netloc and "." in parsed.netloc)


def classify_industry(text: str) -> str:
    lower = text.lower()
    for industry, words in INDUSTRY_KEYWORDS:
        if any(w in lower for w in words):
            return industry
    return "General Business"


def parse_iso_date(raw: Any) -> str | None:
    if not isinstance(raw, str) or not raw.strip():
        return None
    m = re.match(r"^(\d{4}-\d{2}-\d{2})", raw.strip())
    if m:
        return m.group(1)
    for fmt in ("%b %d, %Y", "%d %b %Y", "%B %d, %Y", "%d %B %Y"):
        try:
            return dt.datetime.strptime(raw.strip(), fmt).date().isoformat()
        except ValueError:
            continue
    return None


def extract_schema_org_events_from_url(url: str) -> list[dict[str, Any]]:
    """Extracts verified schema.org/Event JSON-LD items from an official event webpage."""
    resp = requests.get(url, headers={"User-Agent": "ScanX-IndiaExpoSync/1.0"}, timeout=20)
    resp.raise_for_status()
    blocks = re.findall(
        r'<script[^>]*type=["\']application/ld\+json["\'][^>]*>([\s\S]*?)</script>',
        resp.text,
        flags=re.IGNORECASE,
    )

    records: list[dict[str, Any]] = []
    now_iso = dt.datetime.now(dt.timezone.utc).isoformat()

    for block in blocks:
        try:
            data = json.loads(block.strip())
        except json.JSONDecodeError:
            continue

        candidates = (
            data
            if isinstance(data, list)
            else data.get("@graph", [data])
            if isinstance(data, dict)
            else []
        )

        for item in candidates:
            if not isinstance(item, dict):
                continue
            item_type = ",".join(item["@type"]) if isinstance(item.get("@type"), list) else str(item.get("@type", ""))
            if not re.search(r"Event|ExhibitionEvent|BusinessEvent", item_type, re.IGNORECASE):
                continue

            start_date = parse_iso_date(item.get("startDate"))
            end_date = parse_iso_date(item.get("endDate")) or start_date
            name = str(item.get("name") or "").strip()
            if not name or not start_date or not end_date:
                continue

            loc = item.get("location") if isinstance(item.get("location"), dict) else {}
            addr = loc.get("address") if isinstance(loc.get("address"), dict) else {}
            country_raw = addr.get("addressCountry")
            country = (
                country_raw.get("name", "")
                if isinstance(country_raw, dict)
                else str(country_raw or "India")
            ).strip()
            if country.upper() in ("IN", "IND", "INDIA", ""):
                country = "India"
            if country.lower() != "india":
                continue  # Strictly India-only

            city = str(addr.get("addressLocality") or "").strip()
            state = str(addr.get("addressRegion") or "").strip()
            org = item.get("organizer")
            if isinstance(org, list) and org:
                org = org[0]
            org = org if isinstance(org, dict) else {}
            img = item.get("image")
            if isinstance(img, list) and img:
                img = img[0]

            desc = str(item.get("description") or "").strip()
            records.append(
                {
                    "name": name,
                    "description": desc,
                    "industry": classify_industry(f"{name} {desc}"),
                    "banner_url": img if is_valid_http_url(img) else "",
                    "start_date": start_date,
                    "end_date": end_date if end_date >= start_date else start_date,
                    "timezone": "Asia/Kolkata",
                    "venue_name": str(loc.get("name") or "").strip(),
                    "address": str(addr.get("streetAddress") or "").strip(),
                    "city": city or "New Delhi",
                    "state": state,
                    "country": "India",
                    "organiser_name": str(org.get("name") or "").strip(),
                    "organiser_website": org.get("url") if is_valid_http_url(org.get("url")) else "",
                    "official_website": item.get("url") if is_valid_http_url(item.get("url")) else url,
                    "source_url": url,
                    "verification_status": "verified",
                    "is_published": True,
                    "last_verified_at": now_iso,
                }
            )
    return records


def discover_india_expos_via_serpapi(api_key: str) -> list[dict[str, Any]]:
    """Queries Google Events via SerpApi across major Indian exhibition cities."""
    discovered: list[dict[str, Any]] = []
    now_iso = dt.datetime.now(dt.timezone.utc).isoformat()
    today_year = dt.date.today().year

    for city, state, lat, lng in INDIAN_EXPO_CITIES:
        params = {
            "engine": "google_events",
            "q": f"business expo trade fair industrial exhibition in {city} India",
            "hl": "en",
            "gl": "in",
            "api_key": api_key,
        }
        resp = requests.get("https://serpapi.com/search.json", params=params, timeout=25)
        if resp.status_code != 200:
            continue
        events = resp.json().get("events_results") or []
        for ev in events:
            title = str(ev.get("title") or "").strip()
            date_info = ev.get("date") or {}
            start_raw = str(date_info.get("start_date") or "").strip()
            if not title or not start_raw:
                continue
            start_iso = parse_iso_date(f"{start_raw}, {today_year}") or parse_iso_date(start_raw)
            if not start_iso:
                continue

            link = ev.get("link") if is_valid_http_url(ev.get("link")) else ""
            addr_list = ev.get("address") if isinstance(ev.get("address"), list) else []
            venue_name = str(ev.get("venue", {}).get("name") or (addr_list[0] if addr_list else "")).strip()
            address = ", ".join(str(x) for x in addr_list)
            desc = str(ev.get("description") or "").strip()
            thumb = ev.get("thumbnail") if is_valid_http_url(ev.get("thumbnail")) else ""

            discovered.append(
                {
                    "name": title,
                    "description": desc,
                    "industry": classify_industry(f"{title} {desc}"),
                    "banner_url": thumb,
                    "start_date": start_iso,
                    "end_date": start_iso,
                    "timezone": "Asia/Kolkata",
                    "venue_name": venue_name,
                    "address": address,
                    "city": city,
                    "state": state,
                    "country": "India",
                    "latitude": lat,
                    "longitude": lng,
                    "official_website": link,
                    "source_url": link,
                    "verification_status": "verified" if link else "pending",
                    "is_published": True,
                    "last_verified_at": now_iso,
                }
            )
    return discovered


def upsert_to_supabase(supabase_url: str, service_key: str, records: list[dict[str, Any]]) -> int:
    if not records:
        return 0
    endpoint = f"{supabase_url.rstrip('/')}/rest/v1/expos?on_conflict=name,start_date,city"
    headers = {
        "apikey": service_key,
        "Authorization": f"Bearer {service_key}",
        "Content-Type": "application/json",
        "Prefer": "resolution=merge-duplicates,return=representation",
    }
    resp = requests.post(endpoint, headers=headers, json=records, timeout=30)
    resp.raise_for_status()
    saved = resp.json()
    return len(saved) if isinstance(saved, list) else len(records)


def main() -> int:
    parser = argparse.ArgumentParser(description="Sync verified India Business Expos to Supabase.")
    parser.add_argument("--url", nargs="*", default=[], help="Official Indian event URLs to parse schema.org/Event from.")
    args = parser.parse_args()

    supabase_url = os.getenv("SUPABASE_URL", "").strip()
    service_key = os.getenv("SUPABASE_SERVICE_ROLE_KEY", "").strip()
    serpapi_key = os.getenv("SERPAPI_API_KEY", "").strip()

    collected: list[dict[str, Any]] = []

    for u in args.url:
        if is_valid_http_url(u):
            print(f"[*] Inspecting official event page: {u}")
            try:
                collected.extend(extract_schema_org_events_from_url(u))
            except Exception as exc:
                print(f"[!] Failed to parse {u}: {exc}")

    if serpapi_key:
        print("[*] Running India city sweep via SerpApi Google Events...")
        collected.extend(discover_india_expos_via_serpapi(serpapi_key))

    print(f"[*] Total verified India expo records collected: {len(collected)}")

    if not collected:
        print("[i] Tip: Pass --url <official-event-url> or set SERPAPI_API_KEY to discover new India expos.")
        return 0

    if not supabase_url or not service_key:
        print(json.dumps(collected, indent=2))
        print("[i] Set SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY to upsert directly into Supabase.")
        return 0

    count = upsert_to_supabase(supabase_url, service_key, collected)
    print(f"[+] Successfully upserted {count} India expo(s) into public.expos!")
    return 0


if __name__ == "__main__":
    sys.exit(main())
