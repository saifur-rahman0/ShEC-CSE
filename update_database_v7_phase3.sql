-- ============================================================================
-- ShEC CPC - Phase 3 Database Enhancements (Alumni, Referrals, CP Handles)
-- Safe & Idempotent
-- ============================================================================

-- 1. Alumni social & mentorship fields
DO $$
BEGIN
  IF to_regclass('public.alumni') IS NOT NULL THEN
    ALTER TABLE public.alumni ADD COLUMN IF NOT EXISTS github_url TEXT DEFAULT '';
    ALTER TABLE public.alumni ADD COLUMN IF NOT EXISTS city TEXT DEFAULT '';
    ALTER TABLE public.alumni ADD COLUMN IF NOT EXISTS mentorship_bio TEXT DEFAULT '';
  END IF;
END $$;

-- 2. Job referrals from alumni
DO $$
BEGIN
  IF to_regclass('public.jobs') IS NOT NULL THEN
    ALTER TABLE public.jobs ADD COLUMN IF NOT EXISTS is_referral BOOLEAN DEFAULT FALSE;
    ALTER TABLE public.jobs ADD COLUMN IF NOT EXISTS referred_by TEXT DEFAULT '';
  END IF;
END $$;

-- 3. Competitive Programming handles on profiles
DO $$
BEGIN
  IF to_regclass('public.profiles') IS NOT NULL THEN
    ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS codeforces_handle TEXT DEFAULT '';
    ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS vjudge_handle TEXT DEFAULT '';
  END IF;
END $$;
