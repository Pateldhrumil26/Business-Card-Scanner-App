export interface ExpoSource {
  id: string;
  name: string;
  url: string;
  city: string;
  state: string;
  country: string;
  is_active: boolean;
  last_synced_at: string | null;
  last_sync_status: 'pending' | 'synced' | 'reachable' | 'unreachable';
  last_sync_message: string;
  last_synced_count: number;
  created_at: string;
  updated_at: string;
}

export interface ExpoRecord {
  id: string;
  name: string;
  description: string;
  industry: string;
  banner_url: string;
  start_date: string;
  end_date: string;
  timezone: string;
  venue_name: string;
  address: string;
  city: string;
  state: string;
  country: string;
  organiser_name: string;
  organiser_website: string;
  visitor_registration_status: 'open' | 'closed' | 'soon' | 'unknown';
  visitor_registration_url: string;
  exhibitor_registration_status: 'open' | 'closed' | 'soon' | 'unknown';
  exhibitor_registration_url: string;
  official_website: string;
  source_url: string;
  source_id: string | null;
  verification_status: 'verified' | 'pending' | 'unverified';
  is_published: boolean;
  is_featured: boolean;
  last_verified_at: string | null;
}

export const INDIA_INDUSTRIES = [
  'Manufacturing & Engineering',
  'LED & Lighting',
  'Energy & Electrical',
  'Technology & AI',
  'Healthcare & Pharma',
  'Industrial Automation',
  'Textiles & Apparel',
  'Food & Hospitality',
  'Construction & Real Estate',
  'Automotive & Mobility',
  'Finance & Fintech',
  'General Business',
];
