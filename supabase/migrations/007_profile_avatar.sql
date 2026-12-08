-- Add avatar_url column to public.profiles for user profile photos
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS avatar_url TEXT;
