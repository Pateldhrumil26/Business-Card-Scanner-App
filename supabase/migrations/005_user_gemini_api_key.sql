-- Add per-user Gemini API key column to public.profiles
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS gemini_api_key TEXT NOT NULL DEFAULT '';
