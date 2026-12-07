-- ============================================================================
-- ShEC CPC - Database Security Audit & RLS Hardening Script (Phase 1 / v5)
-- Safe & Idempotent: Checks table existence before applying policies.
-- ============================================================================

-- 1. Security-definer helper functions (prevents recursive RLS lookups on profiles)
CREATE OR REPLACE FUNCTION public.is_club_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE id = auth.uid()
      AND role IN ('committee'::user_role, 'superuser'::user_role)
  );
$$;

CREATE OR REPLACE FUNCTION public.is_superuser()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE id = auth.uid()
      AND role = 'superuser'::user_role
  );
$$;

CREATE OR REPLACE FUNCTION public.has_committee_permission(perm_name TEXT)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  allowed BOOLEAN := FALSE;
BEGIN
  IF public.is_superuser() THEN
    RETURN TRUE;
  END IF;

  IF NOT public.is_club_admin() THEN
    RETURN FALSE;
  END IF;

  -- President & Vice President receive full committee access
  IF EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid()
      AND designation IN ('President', 'Vice President')
  ) THEN
    RETURN TRUE;
  END IF;

  IF to_regclass('public.committee_permissions') IS NULL THEN
    RETURN FALSE;
  END IF;

  IF perm_name !~ '^[a-z_]+$' THEN
    RETURN FALSE;
  END IF;

  EXECUTE format(
    'SELECT COALESCE((SELECT %I FROM public.committee_permissions WHERE user_id = $1), FALSE)',
    perm_name
  )
  INTO allowed
  USING auth.uid();

  RETURN COALESCE(allowed, FALSE);
END;
$$;

-- ============================================================================
-- 2. Accounting Tables (club_member_fees, club_expenses)
-- ============================================================================
DO $$
BEGIN
  IF to_regclass('public.club_member_fees') IS NOT NULL THEN
    ALTER TABLE public.club_member_fees ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Authenticated users can view club_member_fees" ON public.club_member_fees;
    DROP POLICY IF EXISTS "Accounting admins can manage club_member_fees" ON public.club_member_fees;

    CREATE POLICY "Authenticated users can view club_member_fees"
      ON public.club_member_fees FOR SELECT
      TO authenticated
      USING (true);

    CREATE POLICY "Accounting admins can manage club_member_fees"
      ON public.club_member_fees FOR ALL
      TO authenticated
      USING (public.has_committee_permission('can_manage_accounting'))
      WITH CHECK (public.has_committee_permission('can_manage_accounting'));
  END IF;

  IF to_regclass('public.club_expenses') IS NOT NULL THEN
    ALTER TABLE public.club_expenses ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Authenticated users can view club_expenses" ON public.club_expenses;
    DROP POLICY IF EXISTS "Accounting admins can manage club_expenses" ON public.club_expenses;

    CREATE POLICY "Authenticated users can view club_expenses"
      ON public.club_expenses FOR SELECT
      TO authenticated
      USING (true);

    CREATE POLICY "Accounting admins can manage club_expenses"
      ON public.club_expenses FOR ALL
      TO authenticated
      USING (public.has_committee_permission('can_manage_accounting'))
      WITH CHECK (public.has_committee_permission('can_manage_accounting'));
  END IF;
END $$;

-- ============================================================================
-- 3. Activity Logs & Committee Permissions
-- ============================================================================
DO $$
BEGIN
  IF to_regclass('public.activity_logs') IS NOT NULL THEN
    ALTER TABLE public.activity_logs ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Committee can read activity_logs" ON public.activity_logs;
    DROP POLICY IF EXISTS "Committee can insert own activity_logs" ON public.activity_logs;

    CREATE POLICY "Committee can read activity_logs"
      ON public.activity_logs FOR SELECT
      TO authenticated
      USING (public.is_club_admin());

    CREATE POLICY "Committee can insert own activity_logs"
      ON public.activity_logs FOR INSERT
      TO authenticated
      WITH CHECK (auth.uid() = user_id AND public.is_club_admin());
  END IF;

  IF to_regclass('public.committee_permissions') IS NOT NULL THEN
    ALTER TABLE public.committee_permissions ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Committee can read permissions" ON public.committee_permissions;
    DROP POLICY IF EXISTS "Superusers and Presidents manage permissions" ON public.committee_permissions;

    CREATE POLICY "Committee can read permissions"
      ON public.committee_permissions FOR SELECT
      TO authenticated
      USING (auth.uid() = user_id OR public.is_club_admin());

    CREATE POLICY "Superusers and Presidents manage permissions"
      ON public.committee_permissions FOR ALL
      TO authenticated
      USING (
        public.is_superuser() OR EXISTS (
          SELECT 1 FROM public.profiles
          WHERE id = auth.uid() AND designation IN ('President', 'Vice President')
        )
      )
      WITH CHECK (
        public.is_superuser() OR EXISTS (
          SELECT 1 FROM public.profiles
          WHERE id = auth.uid() AND designation IN ('President', 'Vice President')
        )
      );
  END IF;
END $$;

-- ============================================================================
-- 4. Governance (Polls & Elections) — Prevent Vote Tampering
-- ============================================================================
DO $$
BEGIN
  IF to_regclass('public.polls') IS NOT NULL THEN
    ALTER TABLE public.polls ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Authenticated users read polls" ON public.polls;
    DROP POLICY IF EXISTS "Governance admins manage polls" ON public.polls;

    CREATE POLICY "Authenticated users read polls"
      ON public.polls FOR SELECT TO authenticated USING (true);
    CREATE POLICY "Governance admins manage polls"
      ON public.polls FOR ALL TO authenticated
      USING (public.has_committee_permission('can_manage_governance'))
      WITH CHECK (public.has_committee_permission('can_manage_governance'));
  END IF;

  IF to_regclass('public.poll_options') IS NOT NULL THEN
    ALTER TABLE public.poll_options ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Authenticated users read poll_options" ON public.poll_options;
    DROP POLICY IF EXISTS "Governance admins manage poll_options" ON public.poll_options;

    CREATE POLICY "Authenticated users read poll_options"
      ON public.poll_options FOR SELECT TO authenticated USING (true);
    CREATE POLICY "Governance admins manage poll_options"
      ON public.poll_options FOR ALL TO authenticated
      USING (public.has_committee_permission('can_manage_governance'))
      WITH CHECK (public.has_committee_permission('can_manage_governance'));
  END IF;

  IF to_regclass('public.poll_votes') IS NOT NULL THEN
    ALTER TABLE public.poll_votes ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Authenticated users read poll_votes" ON public.poll_votes;
    DROP POLICY IF EXISTS "Users cast own poll vote once" ON public.poll_votes;

    CREATE POLICY "Authenticated users read poll_votes"
      ON public.poll_votes FOR SELECT TO authenticated USING (true);
    CREATE POLICY "Users cast own poll vote once"
      ON public.poll_votes FOR INSERT TO authenticated
      WITH CHECK (auth.uid() = user_id);
  END IF;

  IF to_regclass('public.elections') IS NOT NULL THEN
    ALTER TABLE public.elections ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Authenticated users read elections" ON public.elections;
    DROP POLICY IF EXISTS "Governance admins manage elections" ON public.elections;

    CREATE POLICY "Authenticated users read elections"
      ON public.elections FOR SELECT TO authenticated USING (true);
    CREATE POLICY "Governance admins manage elections"
      ON public.elections FOR ALL TO authenticated
      USING (public.has_committee_permission('can_manage_governance'))
      WITH CHECK (public.has_committee_permission('can_manage_governance'));
  END IF;

  IF to_regclass('public.election_positions') IS NOT NULL THEN
    ALTER TABLE public.election_positions ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Authenticated users read election_positions" ON public.election_positions;
    DROP POLICY IF EXISTS "Governance admins manage election_positions" ON public.election_positions;

    CREATE POLICY "Authenticated users read election_positions"
      ON public.election_positions FOR SELECT TO authenticated USING (true);
    CREATE POLICY "Governance admins manage election_positions"
      ON public.election_positions FOR ALL TO authenticated
      USING (public.has_committee_permission('can_manage_governance'))
      WITH CHECK (public.has_committee_permission('can_manage_governance'));
  END IF;

  IF to_regclass('public.election_candidates') IS NOT NULL THEN
    ALTER TABLE public.election_candidates ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Authenticated users read election_candidates" ON public.election_candidates;
    DROP POLICY IF EXISTS "Users apply for candidacy" ON public.election_candidates;
    DROP POLICY IF EXISTS "Governance admins manage candidates" ON public.election_candidates;

    CREATE POLICY "Authenticated users read election_candidates"
      ON public.election_candidates FOR SELECT TO authenticated USING (true);
    CREATE POLICY "Users apply for candidacy"
      ON public.election_candidates FOR INSERT TO authenticated
      WITH CHECK (auth.uid() = candidate_id OR public.has_committee_permission('can_manage_governance'));
    CREATE POLICY "Governance admins manage candidates"
      ON public.election_candidates FOR UPDATE TO authenticated
      USING (public.has_committee_permission('can_manage_governance'))
      WITH CHECK (public.has_committee_permission('can_manage_governance'));
    CREATE POLICY "Governance admins delete candidates"
      ON public.election_candidates FOR DELETE TO authenticated
      USING (public.has_committee_permission('can_manage_governance'));
  END IF;

  IF to_regclass('public.election_votes') IS NOT NULL THEN
    ALTER TABLE public.election_votes ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Users read own election_votes" ON public.election_votes;
    DROP POLICY IF EXISTS "Users cast own election_votes" ON public.election_votes;

    CREATE POLICY "Users read own election_votes"
      ON public.election_votes FOR SELECT TO authenticated
      USING (auth.uid() = voter_id OR public.has_committee_permission('can_manage_governance'));
    CREATE POLICY "Users cast own election_votes"
      ON public.election_votes FOR INSERT TO authenticated
      WITH CHECK (auth.uid() = voter_id);
  END IF;

  IF to_regclass('public.election_candidate_endorsements') IS NOT NULL THEN
    ALTER TABLE public.election_candidate_endorsements ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Authenticated users read endorsements" ON public.election_candidate_endorsements;
    DROP POLICY IF EXISTS "Users manage own endorsements" ON public.election_candidate_endorsements;

    CREATE POLICY "Authenticated users read endorsements"
      ON public.election_candidate_endorsements FOR SELECT TO authenticated USING (true);
    CREATE POLICY "Users manage own endorsements"
      ON public.election_candidate_endorsements FOR ALL TO authenticated
      USING (auth.uid() = endorser_id)
      WITH CHECK (auth.uid() = endorser_id);
  END IF;
END $$;

-- ============================================================================
-- 5. DUCMC Result Metadata Tables
-- ============================================================================
DO $$
BEGIN
  IF to_regclass('public."DUCMC_sessions_id"') IS NOT NULL THEN
    ALTER TABLE public."DUCMC_sessions_id" ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Enable public read access for DUCMC_sessions_id" ON public."DUCMC_sessions_id";
    DROP POLICY IF EXISTS "Enable write access for DUCMC_sessions_id" ON public."DUCMC_sessions_id";

    CREATE POLICY "Enable public read access for DUCMC_sessions_id"
      ON public."DUCMC_sessions_id" FOR SELECT USING (true);
    CREATE POLICY "Enable write access for DUCMC_sessions_id"
      ON public."DUCMC_sessions_id" FOR ALL TO authenticated
      USING (public.has_committee_permission('can_manage_results'))
      WITH CHECK (public.has_committee_permission('can_manage_results'));
  END IF;

  IF to_regclass('public."DUCMC_exams_id"') IS NOT NULL THEN
    ALTER TABLE public."DUCMC_exams_id" ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Enable public read access for DUCMC_exams_id" ON public."DUCMC_exams_id";
    DROP POLICY IF EXISTS "Enable write access for DUCMC_exams_id" ON public."DUCMC_exams_id";

    CREATE POLICY "Enable public read access for DUCMC_exams_id"
      ON public."DUCMC_exams_id" FOR SELECT USING (true);
    CREATE POLICY "Enable write access for DUCMC_exams_id"
      ON public."DUCMC_exams_id" FOR ALL TO authenticated
      USING (public.has_committee_permission('can_manage_results'))
      WITH CHECK (public.has_committee_permission('can_manage_results'));
  END IF;
END $$;

-- ============================================================================
-- 6. User-Owned Bookmarks, Reactions, Feedbacks & Mentorship
-- ============================================================================
DO $$
BEGIN
  IF to_regclass('public.notice_bookmarks') IS NOT NULL THEN
    ALTER TABLE public.notice_bookmarks ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Users manage own notice_bookmarks" ON public.notice_bookmarks;
    CREATE POLICY "Users manage own notice_bookmarks"
      ON public.notice_bookmarks FOR ALL TO authenticated
      USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
  END IF;

  IF to_regclass('public.job_bookmarks') IS NOT NULL THEN
    ALTER TABLE public.job_bookmarks ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Users manage own job_bookmarks" ON public.job_bookmarks;
    CREATE POLICY "Users manage own job_bookmarks"
      ON public.job_bookmarks FOR ALL TO authenticated
      USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
  END IF;

  IF to_regclass('public.resource_bookmarks') IS NOT NULL THEN
    ALTER TABLE public.resource_bookmarks ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Users manage own resource_bookmarks" ON public.resource_bookmarks;
    CREATE POLICY "Users manage own resource_bookmarks"
      ON public.resource_bookmarks FOR ALL TO authenticated
      USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
  END IF;

  IF to_regclass('public.notice_reactions') IS NOT NULL THEN
    ALTER TABLE public.notice_reactions ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Authenticated users read notice_reactions" ON public.notice_reactions;
    DROP POLICY IF EXISTS "Users manage own notice_reactions" ON public.notice_reactions;
    CREATE POLICY "Authenticated users read notice_reactions"
      ON public.notice_reactions FOR SELECT TO authenticated USING (true);
    CREATE POLICY "Users manage own notice_reactions"
      ON public.notice_reactions FOR ALL TO authenticated
      USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
  END IF;

  IF to_regclass('public.feedbacks') IS NOT NULL THEN
    ALTER TABLE public.feedbacks ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Users submit own feedback" ON public.feedbacks;
    DROP POLICY IF EXISTS "Admins read and delete feedbacks" ON public.feedbacks;
    CREATE POLICY "Users submit own feedback"
      ON public.feedbacks FOR INSERT TO authenticated
      WITH CHECK (user_id IS NULL OR auth.uid() = user_id);
    CREATE POLICY "Admins read and delete feedbacks"
      ON public.feedbacks FOR SELECT TO authenticated
      USING (auth.uid() = user_id OR public.is_club_admin());
    DROP POLICY IF EXISTS "Admins delete feedbacks" ON public.feedbacks;
    CREATE POLICY "Admins delete feedbacks"
      ON public.feedbacks FOR DELETE TO authenticated
      USING (public.is_club_admin());
  END IF;

  IF to_regclass('public.mentorship_requests') IS NOT NULL THEN
    ALTER TABLE public.mentorship_requests ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Users read own mentorship_requests" ON public.mentorship_requests;
    DROP POLICY IF EXISTS "Students create mentorship_requests" ON public.mentorship_requests;
    CREATE POLICY "Users read own mentorship_requests"
      ON public.mentorship_requests FOR SELECT TO authenticated
      USING (auth.uid() = student_id OR auth.uid() = alumni_id OR public.is_club_admin());
    CREATE POLICY "Students create mentorship_requests"
      ON public.mentorship_requests FOR INSERT TO authenticated
      WITH CHECK (auth.uid() = student_id);
  END IF;

  -- Certificates & Templates
  IF to_regclass('public.certificates') IS NOT NULL THEN
    ALTER TABLE public.certificates ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Authenticated users read certificates" ON public.certificates;
    DROP POLICY IF EXISTS "Admins manage certificates" ON public.certificates;
    CREATE POLICY "Authenticated users read certificates"
      ON public.certificates FOR SELECT TO authenticated USING (true);
    CREATE POLICY "Admins manage certificates"
      ON public.certificates FOR ALL TO authenticated
      USING (public.is_club_admin())
      WITH CHECK (public.is_club_admin());
  END IF;

  IF to_regclass('public.certificate_templates') IS NOT NULL THEN
    ALTER TABLE public.certificate_templates ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Authenticated users read certificate_templates" ON public.certificate_templates;
    DROP POLICY IF EXISTS "Admins manage certificate_templates" ON public.certificate_templates;
    CREATE POLICY "Authenticated users read certificate_templates"
      ON public.certificate_templates FOR SELECT TO authenticated USING (true);
    CREATE POLICY "Admins manage certificate_templates"
      ON public.certificate_templates FOR ALL TO authenticated
      USING (public.is_club_admin())
      WITH CHECK (public.is_club_admin());
  END IF;

  IF to_regclass('public.issued_certificates') IS NOT NULL THEN
    ALTER TABLE public.issued_certificates ENABLE ROW LEVEL SECURITY;
    DROP POLICY IF EXISTS "Authenticated users read issued_certificates" ON public.issued_certificates;
    DROP POLICY IF EXISTS "Admins manage issued_certificates" ON public.issued_certificates;
    CREATE POLICY "Authenticated users read issued_certificates"
      ON public.issued_certificates FOR SELECT TO authenticated USING (true);
    CREATE POLICY "Admins manage issued_certificates"
      ON public.issued_certificates FOR ALL TO authenticated
      USING (public.is_club_admin())
      WITH CHECK (public.is_club_admin());
  END IF;
END $$;

-- ============================================================================
-- 7. Atomic Vote Increment RPCs (Prevents Client-Side Vote Count Tampering)
-- ============================================================================
CREATE OR REPLACE FUNCTION public.increment_poll_vote_count(target_option_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF to_regclass('public.poll_options') IS NOT NULL THEN
    UPDATE public.poll_options
    SET vote_count = COALESCE(vote_count, 0) + 1
    WHERE id = target_option_id;
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.increment_candidate_vote_count(target_candidate_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF to_regclass('public.election_candidates') IS NOT NULL THEN
    UPDATE public.election_candidates
    SET vote_count = COALESCE(vote_count, 0) + 1
    WHERE id = target_candidate_id;
  END IF;
END;
$$;

