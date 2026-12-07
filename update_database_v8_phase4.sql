-- ============================================================================
-- ShEC CPC - Phase 4 Database Enhancements (One-Vote-Per-Voter Integrity)
-- Safe & Idempotent
-- ============================================================================

DO $$
BEGIN
  -- Prevent duplicate votes for the same position by the same voter
  IF to_regclass('public.election_votes') IS NOT NULL THEN
    IF NOT EXISTS (
      SELECT 1 FROM pg_constraint
      WHERE conname = 'unique_election_vote_per_position'
    ) THEN
      ALTER TABLE public.election_votes
        ADD CONSTRAINT unique_election_vote_per_position UNIQUE (position_id, voter_id);
    END IF;
  END IF;

  -- Prevent duplicate votes on the same poll by the same user
  IF to_regclass('public.poll_votes') IS NOT NULL THEN
    IF NOT EXISTS (
      SELECT 1 FROM pg_constraint
      WHERE conname = 'unique_poll_vote_per_user'
    ) THEN
      ALTER TABLE public.poll_votes
        ADD CONSTRAINT unique_poll_vote_per_user UNIQUE (poll_id, user_id);
    END IF;
  END IF;
END $$;
