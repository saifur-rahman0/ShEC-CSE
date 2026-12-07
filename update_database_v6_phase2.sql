-- ============================================================================
-- ShEC CPC - Phase 2 Database Enhancements (Messenger Replies & Media)
-- Safe & Idempotent
-- ============================================================================

DO $$
BEGIN
  IF to_regclass('public.messages') IS NOT NULL THEN
    ALTER TABLE public.messages ADD COLUMN IF NOT EXISTS reply_to_id UUID;
    ALTER TABLE public.messages ADD COLUMN IF NOT EXISTS reply_preview TEXT;
    ALTER TABLE public.messages ADD COLUMN IF NOT EXISTS image_url TEXT;
  END IF;
END $$;
