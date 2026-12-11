-- ============================================================================
-- ShEC CPC (ShEC_CSE) — Full Production PostgreSQL Schema
-- Extracted from Supabase Project: uwysmihmfdoftvsvyqad (PostgreSQL 17)
-- NOTE: Replace <YOUR_SERVICE_ROLE_KEY> in the Edge Function webhook trigger
--       before executing on a fresh Supabase/VPS instance.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Extensions
-- ----------------------------------------------------------------------------
CREATE SCHEMA IF NOT EXISTS extensions;
CREATE EXTENSION IF NOT EXISTS "uuid-ossp" WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS pg_net WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS pg_cron WITH SCHEMA pg_catalog;

SET search_path = public, extensions;

-- ----------------------------------------------------------------------------
-- 2. Custom Types / Enums
-- ----------------------------------------------------------------------------
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type t JOIN pg_namespace n ON n.oid = t.typnamespace WHERE t.typname = 'user_role' AND n.nspname = 'public') THEN
        CREATE TYPE public.user_role AS ENUM ('member', 'committee', 'superuser');
    END IF;
END $$;

-- ----------------------------------------------------------------------------
-- 3. Sequences
-- ----------------------------------------------------------------------------
CREATE SEQUENCE IF NOT EXISTS public.certificates_serial_index_seq
    AS integer
    START WITH 1
    INCREMENT BY 1;

-- ----------------------------------------------------------------------------
-- 4. Tables (Topologically ordered by Foreign Keys)
-- ----------------------------------------------------------------------------

-- Table: public.DUCMC_exams_id
CREATE TABLE IF NOT EXISTS public."DUCMC_exams_id" (
    exam_id text NOT NULL,
    exam_name text NOT NULL,
    session text,
    semester integer,
    is_improvement boolean DEFAULT false,
    improves_semester integer,
    CONSTRAINT "DUCMC_exams_id_pkey" PRIMARY KEY (exam_id)
);

-- Table: public.DUCMC_sessions_id
CREATE TABLE IF NOT EXISTS public."DUCMC_sessions_id" (
    sess_id text NOT NULL,
    session text NOT NULL,
    CONSTRAINT "DUCMC_sessions_id_pkey" PRIMARY KEY (sess_id)
);

-- Table: public.activity_logs
CREATE TABLE IF NOT EXISTS public.activity_logs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid,
    user_name text DEFAULT ''::text NOT NULL,
    user_designation text DEFAULT ''::text NOT NULL,
    action text NOT NULL,
    module text NOT NULL,
    entity_title text DEFAULT ''::text NOT NULL,
    entity_id text,
    metadata jsonb,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT activity_logs_pkey PRIMARY KEY (id)
);

-- Table: public.app_updates
CREATE TABLE IF NOT EXISTS public.app_updates (
    id uuid DEFAULT uuid_generate_v4() NOT NULL,
    version text NOT NULL,
    build_number integer NOT NULL,
    download_url text NOT NULL,
    release_notes text DEFAULT ''::text,
    created_at timestamp with time zone DEFAULT now(),
    is_major boolean DEFAULT false,
    CONSTRAINT app_updates_pkey PRIMARY KEY (id)
);

-- Table: public.chat_rooms
CREATE TABLE IF NOT EXISTS public.chat_rooms (
    id uuid DEFAULT uuid_generate_v4() NOT NULL,
    name text NOT NULL,
    description text,
    type text NOT NULL,
    icon_key text,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT chat_rooms_pkey PRIMARY KEY (id),
    CONSTRAINT chat_rooms_type_check CHECK (type = ANY (ARRAY['committee'::text, 'general'::text, 'problem_solving'::text]))
);

-- Table: public.contests
CREATE TABLE IF NOT EXISTS public.contests (
    id uuid DEFAULT uuid_generate_v4() NOT NULL,
    title text NOT NULL,
    platform text NOT NULL,
    level text NOT NULL,
    date text NOT NULL,
    url text NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    is_approved boolean DEFAULT false,
    is_visible boolean DEFAULT true,
    created_by_name text DEFAULT ''::text,
    description text,
    CONSTRAINT contests_pkey PRIMARY KEY (id)
);

-- Table: public.contributors
CREATE TABLE IF NOT EXISTS public.contributors (
    id uuid DEFAULT uuid_generate_v4() NOT NULL,
    name text NOT NULL,
    role text NOT NULL,
    github_url text DEFAULT ''::text,
    linkedin_url text DEFAULT ''::text,
    image_path text DEFAULT ''::text,
    contribution text DEFAULT ''::text,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT contributors_pkey PRIMARY KEY (id)
);

-- Table: public.feedbacks
CREATE TABLE IF NOT EXISTS public.feedbacks (
    id uuid DEFAULT uuid_generate_v4() NOT NULL,
    user_id uuid,
    user_name text NOT NULL,
    rating integer NOT NULL,
    comment text NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    feedback_type text DEFAULT 'general'::text,
    severity text,
    screen_context text,
    device_info text,
    status text DEFAULT 'open'::text,
    votes integer DEFAULT 0,
    CONSTRAINT feedbacks_pkey PRIMARY KEY (id),
    CONSTRAINT feedbacks_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE SET NULL
);

-- Table: public.gallery
CREATE TABLE IF NOT EXISTS public.gallery (
    id uuid DEFAULT uuid_generate_v4() NOT NULL,
    title text NOT NULL,
    subtitle text NOT NULL,
    image_path text NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    is_approved boolean DEFAULT false,
    is_visible boolean DEFAULT true,
    created_by_name text DEFAULT ''::text,
    description text DEFAULT ''::text,
    image_paths text[] DEFAULT ARRAY[]::text[],
    CONSTRAINT gallery_pkey PRIMARY KEY (id)
);

-- Table: public.jobs
CREATE TABLE IF NOT EXISTS public.jobs (
    id uuid DEFAULT uuid_generate_v4() NOT NULL,
    company text NOT NULL,
    role text NOT NULL,
    location text NOT NULL,
    salary text NOT NULL,
    deadline text NOT NULL,
    job_type text NOT NULL,
    is_starred boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    is_approved boolean DEFAULT false,
    is_visible boolean DEFAULT true,
    created_by_name text DEFAULT ''::text,
    description text DEFAULT ''::text,
    apply_url text DEFAULT ''::text,
    is_referral boolean DEFAULT false,
    referred_by text DEFAULT ''::text,
    CONSTRAINT jobs_pkey PRIMARY KEY (id),
    CONSTRAINT jobs_job_type_check CHECK (job_type = ANY (ARRAY['Full Time'::text, 'Part Time'::text, 'Internship'::text]))
);

-- Table: public.notices
CREATE TABLE IF NOT EXISTS public.notices (
    id uuid DEFAULT uuid_generate_v4() NOT NULL,
    category text NOT NULL,
    title text NOT NULL,
    tags text[] DEFAULT '{}'::text[] NOT NULL,
    date text DEFAULT to_char(now(), 'DD/MM/YYYY'::text),
    is_pinned boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    description text DEFAULT ''::text,
    image_path text DEFAULT ''::text,
    is_approved boolean DEFAULT false,
    is_visible boolean DEFAULT true,
    created_by_name text DEFAULT ''::text,
    view_count integer DEFAULT 0,
    CONSTRAINT notices_pkey PRIMARY KEY (id),
    CONSTRAINT notices_category_check CHECK (category = ANY (ARRAY['club'::text, 'department'::text]))
);

-- Table: public.profiles
CREATE TABLE IF NOT EXISTS public.profiles (
    id uuid NOT NULL,
    first_name text NOT NULL,
    last_name text NOT NULL,
    batch text NOT NULL,
    session text NOT NULL,
    du_reg text NOT NULL,
    phone text NOT NULL,
    profile_pic text,
    role user_role DEFAULT 'member'::user_role NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    is_approved boolean DEFAULT false,
    designation text DEFAULT 'Member'::text,
    university_id text DEFAULT ''::text,
    class_roll text DEFAULT ''::text,
    is_alumni boolean DEFAULT false,
    email text,
    fcm_token text,
    serial_number text,
    last_seen timestamp with time zone,
    codeforces_handle text DEFAULT ''::text,
    vjudge_handle text DEFAULT ''::text,
    CONSTRAINT profiles_pkey PRIMARY KEY (id),
    CONSTRAINT profiles_du_reg_key UNIQUE (du_reg),
    CONSTRAINT profiles_email_key UNIQUE (email),
    CONSTRAINT profiles_serial_number_key UNIQUE (serial_number),
    CONSTRAINT profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE
);

-- Table: public.subject_information
CREATE TABLE IF NOT EXISTS public.subject_information (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    code text NOT NULL,
    subject_name text NOT NULL,
    credits numeric(4,2) NOT NULL,
    semester integer,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT subject_information_pkey PRIMARY KEY (id),
    CONSTRAINT subject_information_code_key UNIQUE (code)
);

-- Table: public.teachers
CREATE TABLE IF NOT EXISTS public.teachers (
    id uuid DEFAULT uuid_generate_v4() NOT NULL,
    name text NOT NULL,
    designation text NOT NULL,
    phone text DEFAULT ''::text,
    email text DEFAULT ''::text,
    image_path text DEFAULT ''::text,
    is_approved boolean DEFAULT false,
    created_at timestamp with time zone DEFAULT now(),
    is_visible boolean DEFAULT true,
    created_by_name text DEFAULT ''::text,
    areas_of_expertise text[] DEFAULT '{}'::text[],
    office_room text DEFAULT ''::text,
    department text DEFAULT 'CSE'::text,
    join_year text DEFAULT ''::text,
    CONSTRAINT teachers_pkey PRIMARY KEY (id)
);

-- Table: public.weekly_digests
CREATE TABLE IF NOT EXISTS public.weekly_digests (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    title text NOT NULL,
    body text NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT weekly_digests_pkey PRIMARY KEY (id)
);

-- Table: public.alumni
CREATE TABLE IF NOT EXISTS public.alumni (
    id uuid DEFAULT uuid_generate_v4() NOT NULL,
    user_id uuid,
    name text NOT NULL,
    email text DEFAULT ''::text,
    phone text DEFAULT ''::text,
    image_path text DEFAULT ''::text,
    batch text DEFAULT ''::text,
    session text DEFAULT ''::text,
    passing_year text DEFAULT ''::text,
    current_position text DEFAULT ''::text,
    company text DEFAULT ''::text,
    areas_of_expertise text[] DEFAULT '{}'::text[],
    is_approved boolean DEFAULT false,
    is_visible boolean DEFAULT true,
    created_by_name text DEFAULT ''::text,
    created_at timestamp with time zone DEFAULT now(),
    profile_id uuid,
    serial_number text,
    skills text[],
    current_company text,
    linkedin_url text,
    is_open_to_mentor boolean DEFAULT false,
    graduation_year integer,
    github_url text DEFAULT ''::text,
    city text DEFAULT ''::text,
    mentorship_bio text DEFAULT ''::text,
    CONSTRAINT alumni_pkey PRIMARY KEY (id),
    CONSTRAINT alumni_serial_number_key UNIQUE (serial_number),
    CONSTRAINT alumni_profile_id_fkey FOREIGN KEY (profile_id) REFERENCES profiles(id) ON DELETE SET NULL,
    CONSTRAINT alumni_user_id_fkey FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE SET NULL
);

-- Table: public.certificate_templates
CREATE TABLE IF NOT EXISTS public.certificate_templates (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    event_name text NOT NULL,
    event_date date,
    certificate_type text DEFAULT 'participation'::text,
    signatory_name text DEFAULT 'Club President'::text,
    signatory_title text DEFAULT 'President, ShEC Computer Club'::text,
    signature_style text DEFAULT 'stylized'::text,
    issued_count integer DEFAULT 0,
    created_by uuid,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT certificate_templates_pkey PRIMARY KEY (id),
    CONSTRAINT certificate_templates_created_by_fkey FOREIGN KEY (created_by) REFERENCES profiles(id)
);

-- Table: public.certificates
CREATE TABLE IF NOT EXISTS public.certificates (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    serial_number text NOT NULL,
    serial_index integer DEFAULT nextval('certificates_serial_index_seq'::regclass) NOT NULL,
    user_id uuid NOT NULL,
    issued_by uuid NOT NULL,
    member_name text NOT NULL,
    member_batch text,
    member_session text,
    member_designation text,
    storage_path text NOT NULL,
    generated_at timestamp with time zone DEFAULT now() NOT NULL,
    issued_date date,
    certificate_type text DEFAULT 'Appreciation'::text,
    notes text,
    is_alumni boolean DEFAULT false,
    alumni_id uuid,
    CONSTRAINT certificates_pkey PRIMARY KEY (id),
    CONSTRAINT certificates_serial_number_key UNIQUE (serial_number),
    CONSTRAINT certificates_issued_by_fkey FOREIGN KEY (issued_by) REFERENCES profiles(id),
    CONSTRAINT certificates_user_id_fkey FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
);

-- Table: public.club_expenses
CREATE TABLE IF NOT EXISTS public.club_expenses (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    amount numeric(10,2) NOT NULL,
    category character varying(20) DEFAULT 'monthly'::character varying NOT NULL,
    expense_date timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    description text NOT NULL,
    event_name character varying(100),
    recorded_by uuid NOT NULL,
    remarks text,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    CONSTRAINT club_expenses_pkey PRIMARY KEY (id),
    CONSTRAINT club_expenses_amount_check CHECK (amount >= 0::numeric),
    CONSTRAINT club_expenses_category_check CHECK (category::text = ANY (ARRAY['monthly'::character varying, 'event'::character varying, 'yearly'::character varying, 'others'::character varying]::text[])),
    CONSTRAINT club_expenses_recorded_by_fkey FOREIGN KEY (recorded_by) REFERENCES profiles(id)
);

-- Table: public.club_member_fees
CREATE TABLE IF NOT EXISTS public.club_member_fees (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    member_id uuid,
    amount numeric(10,2) NOT NULL,
    month character varying(7) NOT NULL,
    payment_type character varying(20) DEFAULT 'monthly'::character varying NOT NULL,
    event_name character varying(100),
    payment_date timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    received_by uuid NOT NULL,
    remarks text,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    external_source character varying,
    CONSTRAINT club_member_fees_pkey PRIMARY KEY (id),
    CONSTRAINT club_member_fees_amount_check CHECK (amount >= 0::numeric),
    CONSTRAINT club_member_fees_payment_type_check CHECK (payment_type::text = ANY (ARRAY['monthly'::character varying, 'event'::character varying, 'admission'::character varying, 'others'::character varying]::text[])),
    CONSTRAINT club_member_fees_member_id_fkey FOREIGN KEY (member_id) REFERENCES profiles(id) ON DELETE CASCADE,
    CONSTRAINT club_member_fees_received_by_fkey FOREIGN KEY (received_by) REFERENCES profiles(id)
);

-- Table: public.committee_permissions
CREATE TABLE IF NOT EXISTS public.committee_permissions (
    user_id uuid NOT NULL,
    can_manage_notices boolean DEFAULT false,
    can_manage_jobs boolean DEFAULT false,
    can_manage_contests boolean DEFAULT false,
    can_manage_resources boolean DEFAULT false,
    can_manage_accounting boolean DEFAULT false,
    can_approve_members boolean DEFAULT false,
    can_manage_gallery boolean DEFAULT false,
    can_manage_alumni boolean DEFAULT false,
    can_manage_governance boolean DEFAULT false,
    can_manage_department boolean DEFAULT false,
    can_manage_results boolean DEFAULT false,
    can_manage_about boolean DEFAULT false,
    can_manage_club boolean DEFAULT false,
    CONSTRAINT committee_permissions_pkey PRIMARY KEY (user_id),
    CONSTRAINT committee_permissions_user_id_fkey FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
);

-- Table: public.elections
CREATE TABLE IF NOT EXISTS public.elections (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    title text NOT NULL,
    nomination_start timestamp with time zone,
    nomination_end timestamp with time zone,
    voting_start timestamp with time zone,
    voting_end timestamp with time zone,
    status text DEFAULT 'upcoming'::text,
    eligibility text DEFAULT 'all_members'::text,
    created_by uuid,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT elections_pkey PRIMARY KEY (id),
    CONSTRAINT elections_created_by_fkey FOREIGN KEY (created_by) REFERENCES profiles(id)
);

-- Table: public.feedback_votes
CREATE TABLE IF NOT EXISTS public.feedback_votes (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    feedback_id uuid,
    user_id uuid,
    CONSTRAINT feedback_votes_pkey PRIMARY KEY (id),
    CONSTRAINT feedback_votes_feedback_id_user_id_key UNIQUE (feedback_id, user_id),
    CONSTRAINT feedback_votes_feedback_id_fkey FOREIGN KEY (feedback_id) REFERENCES feedbacks(id) ON DELETE CASCADE,
    CONSTRAINT feedback_votes_user_id_fkey FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
);

-- Table: public.job_bookmarks
CREATE TABLE IF NOT EXISTS public.job_bookmarks (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid,
    job_id uuid,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT job_bookmarks_pkey PRIMARY KEY (id),
    CONSTRAINT job_bookmarks_user_id_job_id_key UNIQUE (user_id, job_id),
    CONSTRAINT job_bookmarks_job_id_fkey FOREIGN KEY (job_id) REFERENCES jobs(id) ON DELETE CASCADE,
    CONSTRAINT job_bookmarks_user_id_fkey FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
);

-- Table: public.messages
CREATE TABLE IF NOT EXISTS public.messages (
    id uuid DEFAULT uuid_generate_v4() NOT NULL,
    room_id uuid,
    sender_id uuid,
    sender_name text NOT NULL,
    text text NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    sender_image text,
    reply_to_id uuid,
    reply_preview text,
    image_url text,
    CONSTRAINT messages_pkey PRIMARY KEY (id),
    CONSTRAINT messages_room_id_fkey FOREIGN KEY (room_id) REFERENCES chat_rooms(id) ON DELETE CASCADE,
    CONSTRAINT messages_sender_id_fkey FOREIGN KEY (sender_id) REFERENCES profiles(id)
);

-- Table: public.notice_bookmarks
CREATE TABLE IF NOT EXISTS public.notice_bookmarks (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid,
    notice_id uuid,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT notice_bookmarks_pkey PRIMARY KEY (id),
    CONSTRAINT notice_bookmarks_user_id_notice_id_key UNIQUE (user_id, notice_id),
    CONSTRAINT notice_bookmarks_notice_id_fkey FOREIGN KEY (notice_id) REFERENCES notices(id) ON DELETE CASCADE,
    CONSTRAINT notice_bookmarks_user_id_fkey FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
);

-- Table: public.notice_reactions
CREATE TABLE IF NOT EXISTS public.notice_reactions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid,
    notice_id uuid,
    reaction_type text NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT notice_reactions_pkey PRIMARY KEY (id),
    CONSTRAINT notice_reactions_user_id_notice_id_key UNIQUE (user_id, notice_id),
    CONSTRAINT notice_reactions_notice_id_fkey FOREIGN KEY (notice_id) REFERENCES notices(id) ON DELETE CASCADE,
    CONSTRAINT notice_reactions_user_id_fkey FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
);

-- Table: public.polls
CREATE TABLE IF NOT EXISTS public.polls (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    title text NOT NULL,
    description text,
    is_public boolean DEFAULT false,
    deadline timestamp with time zone,
    created_by uuid,
    created_at timestamp with time zone DEFAULT now(),
    start_time timestamp with time zone DEFAULT now(),
    CONSTRAINT polls_pkey PRIMARY KEY (id),
    CONSTRAINT polls_created_by_fkey FOREIGN KEY (created_by) REFERENCES profiles(id) ON DELETE SET NULL
);

-- Table: public.resources
CREATE TABLE IF NOT EXISTS public.resources (
    id uuid DEFAULT uuid_generate_v4() NOT NULL,
    name text NOT NULL,
    date text NOT NULL,
    session text NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    semester text DEFAULT ''::text,
    file_url text DEFAULT ''::text,
    uploaded_by uuid,
    course_code text,
    resource_type text DEFAULT 'link'::text,
    uploaded_by_alumni boolean DEFAULT false,
    bookmark_count integer DEFAULT 0,
    CONSTRAINT resources_pkey PRIMARY KEY (id),
    CONSTRAINT resources_uploaded_by_fkey FOREIGN KEY (uploaded_by) REFERENCES profiles(id)
);

-- Table: public.results
CREATE TABLE IF NOT EXISTS public.results (
    id uuid DEFAULT uuid_generate_v4() NOT NULL,
    user_id uuid,
    reg_no text NOT NULL,
    exam_id text NOT NULL,
    sess_id text NOT NULL,
    gpa numeric,
    cgpa numeric,
    exam_name text,
    created_at timestamp with time zone DEFAULT now(),
    result_type text DEFAULT 'main'::text,
    calculated_gpa numeric,
    effective_cgpa numeric,
    effective_gpa numeric,
    CONSTRAINT results_pkey PRIMARY KEY (id),
    CONSTRAINT results_user_id_exam_id_key UNIQUE (user_id, exam_id),
    CONSTRAINT results_result_type_check CHECK (result_type = ANY (ARRAY['main'::text, 'improvement'::text])),
    CONSTRAINT fk_results_exam_id FOREIGN KEY (exam_id) REFERENCES "DUCMC_exams_id"(exam_id) ON DELETE SET NULL,
    CONSTRAINT results_user_id_fkey FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
);

-- Table: public.election_positions
CREATE TABLE IF NOT EXISTS public.election_positions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    election_id uuid,
    title text NOT NULL,
    order_index integer DEFAULT 0,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT election_positions_pkey PRIMARY KEY (id),
    CONSTRAINT election_positions_election_id_fkey FOREIGN KEY (election_id) REFERENCES elections(id) ON DELETE CASCADE
);

-- Table: public.issued_certificates
CREATE TABLE IF NOT EXISTS public.issued_certificates (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    template_id uuid,
    recipient_user_id uuid,
    recipient_name text,
    certificate_number text,
    issued_at timestamp with time zone DEFAULT now(),
    pdf_url text,
    CONSTRAINT issued_certificates_pkey PRIMARY KEY (id),
    CONSTRAINT issued_certificates_certificate_number_key UNIQUE (certificate_number),
    CONSTRAINT issued_certificates_recipient_user_id_fkey FOREIGN KEY (recipient_user_id) REFERENCES profiles(id) ON DELETE CASCADE,
    CONSTRAINT issued_certificates_template_id_fkey FOREIGN KEY (template_id) REFERENCES certificate_templates(id) ON DELETE CASCADE
);

-- Table: public.mentorship_requests
CREATE TABLE IF NOT EXISTS public.mentorship_requests (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    student_id uuid,
    alumni_id uuid,
    message text,
    status text DEFAULT 'pending'::text,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT mentorship_requests_pkey PRIMARY KEY (id),
    CONSTRAINT mentorship_requests_alumni_id_fkey FOREIGN KEY (alumni_id) REFERENCES alumni(id) ON DELETE CASCADE,
    CONSTRAINT mentorship_requests_student_id_fkey FOREIGN KEY (student_id) REFERENCES profiles(id) ON DELETE CASCADE
);

-- Table: public.poll_options
CREATE TABLE IF NOT EXISTS public.poll_options (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    poll_id uuid,
    text_value text NOT NULL,
    vote_count integer DEFAULT 0,
    CONSTRAINT poll_options_pkey PRIMARY KEY (id),
    CONSTRAINT poll_options_poll_id_fkey FOREIGN KEY (poll_id) REFERENCES polls(id) ON DELETE CASCADE
);

-- Table: public.resource_bookmarks
CREATE TABLE IF NOT EXISTS public.resource_bookmarks (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid,
    resource_id uuid,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT resource_bookmarks_pkey PRIMARY KEY (id),
    CONSTRAINT resource_bookmarks_user_id_resource_id_key UNIQUE (user_id, resource_id),
    CONSTRAINT resource_bookmarks_resource_id_fkey FOREIGN KEY (resource_id) REFERENCES resources(id) ON DELETE CASCADE,
    CONSTRAINT resource_bookmarks_user_id_fkey FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
);

-- Table: public.subject_results
CREATE TABLE IF NOT EXISTS public.subject_results (
    id uuid DEFAULT uuid_generate_v4() NOT NULL,
    result_id uuid,
    grade text,
    point numeric,
    created_at timestamp with time zone DEFAULT now(),
    subject_id uuid NOT NULL,
    CONSTRAINT subject_results_pkey PRIMARY KEY (id),
    CONSTRAINT fk_subject_results_subject_id FOREIGN KEY (subject_id) REFERENCES subject_information(id) ON DELETE SET NULL,
    CONSTRAINT subject_results_result_id_fkey FOREIGN KEY (result_id) REFERENCES results(id) ON DELETE CASCADE
);

-- Table: public.election_candidates
CREATE TABLE IF NOT EXISTS public.election_candidates (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    position_id uuid,
    candidate_id uuid,
    manifesto text,
    photo_url text,
    vote_count integer DEFAULT 0,
    is_approved boolean DEFAULT false,
    declared_at timestamp with time zone DEFAULT now(),
    pledges text[] DEFAULT '{}'::text[],
    CONSTRAINT election_candidates_pkey PRIMARY KEY (id),
    CONSTRAINT election_candidates_candidate_id_fkey FOREIGN KEY (candidate_id) REFERENCES profiles(id),
    CONSTRAINT election_candidates_position_id_fkey FOREIGN KEY (position_id) REFERENCES election_positions(id) ON DELETE CASCADE
);

-- Table: public.poll_votes
CREATE TABLE IF NOT EXISTS public.poll_votes (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    poll_id uuid,
    option_id uuid,
    user_id uuid,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT poll_votes_pkey PRIMARY KEY (id),
    CONSTRAINT poll_votes_poll_id_user_id_key UNIQUE (poll_id, user_id),
    CONSTRAINT unique_poll_vote_per_user UNIQUE (poll_id, user_id),
    CONSTRAINT poll_votes_option_id_fkey FOREIGN KEY (option_id) REFERENCES poll_options(id) ON DELETE CASCADE,
    CONSTRAINT poll_votes_poll_id_fkey FOREIGN KEY (poll_id) REFERENCES polls(id) ON DELETE CASCADE,
    CONSTRAINT poll_votes_user_id_fkey FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
);

-- Table: public.election_candidate_endorsements
CREATE TABLE IF NOT EXISTS public.election_candidate_endorsements (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    candidate_id uuid,
    endorser_id uuid,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT election_candidate_endorsements_pkey PRIMARY KEY (id),
    CONSTRAINT election_candidate_endorsements_candidate_id_endorser_id_key UNIQUE (candidate_id, endorser_id),
    CONSTRAINT election_candidate_endorsements_candidate_id_fkey FOREIGN KEY (candidate_id) REFERENCES election_candidates(id) ON DELETE CASCADE,
    CONSTRAINT election_candidate_endorsements_endorser_id_fkey FOREIGN KEY (endorser_id) REFERENCES profiles(id) ON DELETE CASCADE
);

-- Table: public.election_votes
CREATE TABLE IF NOT EXISTS public.election_votes (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    position_id uuid,
    voter_id uuid,
    candidate_id uuid,
    voted_at timestamp with time zone DEFAULT now(),
    CONSTRAINT election_votes_pkey PRIMARY KEY (id),
    CONSTRAINT election_votes_position_id_voter_id_key UNIQUE (position_id, voter_id),
    CONSTRAINT unique_election_vote_per_position UNIQUE (position_id, voter_id),
    CONSTRAINT election_votes_candidate_id_fkey FOREIGN KEY (candidate_id) REFERENCES election_candidates(id) ON DELETE CASCADE,
    CONSTRAINT election_votes_position_id_fkey FOREIGN KEY (position_id) REFERENCES election_positions(id) ON DELETE CASCADE,
    CONSTRAINT election_votes_voter_id_fkey FOREIGN KEY (voter_id) REFERENCES profiles(id) ON DELETE CASCADE
);

ALTER SEQUENCE public.certificates_serial_index_seq OWNED BY public.certificates.serial_index;

-- ----------------------------------------------------------------------------
-- 5. Additional Indexes
-- ----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_activity_logs_created_at ON public.activity_logs USING btree (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_activity_logs_module ON public.activity_logs USING btree (module);
CREATE INDEX IF NOT EXISTS idx_activity_logs_user_id ON public.activity_logs USING btree (user_id);

-- ----------------------------------------------------------------------------
-- 6. Functions & RPCs
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.is_superuser()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE id = auth.uid()
      AND role = 'superuser'::user_role
  );
$function$;

CREATE OR REPLACE FUNCTION public.is_club_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE id = auth.uid()
      AND role IN ('committee'::user_role, 'superuser'::user_role)
  );
$function$;

CREATE OR REPLACE FUNCTION public.is_club_admin_v2()
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid()
      AND (role = 'committee'::user_role OR role = 'superuser'::user_role)
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.has_committee_permission(perm_name text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
$function$;

CREATE OR REPLACE FUNCTION public.handle_profile_email_sync()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
BEGIN
    SELECT email INTO NEW.email
    FROM auth.users
    WHERE id = NEW.id;
    RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.cleanup_expired_certificates()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
  DELETE FROM public.certificates WHERE generated_at < now() - INTERVAL '3 days';
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.increment_candidate_vote_count(target_candidate_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF to_regclass('public.election_candidates') IS NOT NULL THEN
    UPDATE public.election_candidates
    SET vote_count = COALESCE(vote_count, 0) + 1
    WHERE id = target_candidate_id;
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.increment_poll_vote_count(target_option_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF to_regclass('public.poll_options') IS NOT NULL THEN
    UPDATE public.poll_options
    SET vote_count = COALESCE(vote_count, 0) + 1
    WHERE id = target_option_id;
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_firebase_secrets()
 RETURNS TABLE(name text, secret text)
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
BEGIN
  RETURN QUERY
  SELECT s.name::text, s.decrypted_secret::text
  FROM vault.decrypted_secrets s
  WHERE s.name IN ('FIREBASE_PROJECT_ID', 'FIREBASE_CLIENT_EMAIL', 'FIREBASE_PRIVATE_KEY');
END;
$function$;

CREATE OR REPLACE FUNCTION public.generate_weekly_digest()
 RETURNS void
 LANGUAGE plpgsql
AS $function$
DECLARE
  new_notices_count int;
  new_jobs_count int;
  new_results_count int;
  digest_title text := 'Smart Weekly Digest';
  digest_body text := '';
BEGIN
  SELECT count(*) INTO new_notices_count FROM notices WHERE created_at >= now() - interval '7 days';
  SELECT count(*) INTO new_jobs_count FROM jobs WHERE created_at >= now() - interval '7 days';
  SELECT count(*) INTO new_results_count FROM results WHERE created_at >= now() - interval '7 days';

  IF (new_notices_count > 0 OR new_jobs_count > 0 OR new_results_count > 0) THEN
    IF new_notices_count > 0 THEN
      digest_body := digest_body || new_notices_count || ' new notice' || CASE WHEN new_notices_count > 1 THEN 's' ELSE '' END;
    END IF;

    IF new_jobs_count > 0 THEN
      IF digest_body <> '' THEN
        digest_body := digest_body || ', ';
      END IF;
      digest_body := digest_body || new_jobs_count || ' new job posting' || CASE WHEN new_jobs_count > 1 THEN 's' ELSE '' END;
    END IF;

    IF new_results_count > 0 THEN
      IF digest_body <> '' THEN
        digest_body := digest_body || ', and ';
      END IF;
      digest_body := digest_body || 'exam results were updated';
    END IF;

    digest_body := digest_body || ' this week.';

    INSERT INTO weekly_digests (title, body) VALUES (digest_title, digest_body);
  END IF;
END;
$function$;

-- ----------------------------------------------------------------------------
-- 7. Triggers
-- ----------------------------------------------------------------------------
DROP TRIGGER IF EXISTS trigger_cleanup_expired_certificates ON public.certificates;
CREATE TRIGGER trigger_cleanup_expired_certificates
    AFTER INSERT ON public.certificates
    FOR EACH ROW EXECUTE FUNCTION public.cleanup_expired_certificates();

DROP TRIGGER IF EXISTS on_profile_inserted_or_updated ON public.profiles;
CREATE TRIGGER on_profile_inserted_or_updated
    BEFORE INSERT OR UPDATE ON public.profiles
    FOR EACH ROW EXECUTE FUNCTION public.handle_profile_email_sync();

-- Edge Function Webhook Triggers (requires Supabase Edge Functions + supabase_functions.http_request)
-- Update the URL / Bearer token if deploying to a different project or self-hosted server.
DO $$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'supabase_functions'
      AND p.proname = 'http_request'
  ) THEN
    DROP TRIGGER IF EXISTS push_on_app_update ON public.app_updates;
    CREATE TRIGGER push_on_app_update AFTER INSERT ON public.app_updates FOR EACH ROW
      EXECUTE FUNCTION supabase_functions.http_request('https://uwysmihmfdoftvsvyqad.supabase.co/functions/v1/send-push', 'POST', '{"Content-Type":"application/json"}', '{}', '5000');

    DROP TRIGGER IF EXISTS push_on_certificate ON public.certificates;
    CREATE TRIGGER push_on_certificate AFTER INSERT ON public.certificates FOR EACH ROW
      EXECUTE FUNCTION supabase_functions.http_request('https://uwysmihmfdoftvsvyqad.supabase.co/functions/v1/send-push', 'POST', '{"Content-Type":"application/json"}', '{}', '5000');

    DROP TRIGGER IF EXISTS push_on_contest ON public.contests;
    CREATE TRIGGER push_on_contest AFTER INSERT ON public.contests FOR EACH ROW
      EXECUTE FUNCTION supabase_functions.http_request('https://uwysmihmfdoftvsvyqad.supabase.co/functions/v1/send-push', 'POST', '{"Content-Type":"application/json"}', '{}', '5000');

    DROP TRIGGER IF EXISTS send_push_on_election ON public.elections;
    CREATE TRIGGER send_push_on_election AFTER INSERT ON public.elections FOR EACH ROW
      EXECUTE FUNCTION supabase_functions.http_request('https://uwysmihmfdoftvsvyqad.supabase.co/functions/v1/send-push', 'POST', '{"Content-type":"application/json"}', '{}', '5000');

    DROP TRIGGER IF EXISTS push_on_job ON public.jobs;
    CREATE TRIGGER push_on_job AFTER INSERT ON public.jobs FOR EACH ROW
      EXECUTE FUNCTION supabase_functions.http_request('https://uwysmihmfdoftvsvyqad.supabase.co/functions/v1/send-push', 'POST', '{"Content-Type":"application/json"}', '{}', '5000');

    DROP TRIGGER IF EXISTS push_on_message ON public.messages;
    CREATE TRIGGER push_on_message AFTER INSERT ON public.messages FOR EACH ROW
      EXECUTE FUNCTION supabase_functions.http_request('https://uwysmihmfdoftvsvyqad.supabase.co/functions/v1/send-push', 'POST', '{"Content-Type":"application/json"}', '{}', '5000');

    DROP TRIGGER IF EXISTS push_on_notice ON public.notices;
    CREATE TRIGGER push_on_notice AFTER INSERT ON public.notices FOR EACH ROW
      EXECUTE FUNCTION supabase_functions.http_request('https://uwysmihmfdoftvsvyqad.supabase.co/functions/v1/send-push', 'POST', '{"Content-Type":"application/json"}', '{}', '5000');

    DROP TRIGGER IF EXISTS send_push_on_poll ON public.polls;
    CREATE TRIGGER send_push_on_poll AFTER INSERT ON public.polls FOR EACH ROW
      EXECUTE FUNCTION supabase_functions.http_request('https://uwysmihmfdoftvsvyqad.supabase.co/functions/v1/send-push', 'POST', '{"Content-type":"application/json"}', '{}', '5000');

    DROP TRIGGER IF EXISTS push_on_weekly_digest ON public.weekly_digests;
    CREATE TRIGGER push_on_weekly_digest AFTER INSERT ON public.weekly_digests FOR EACH ROW
      EXECUTE FUNCTION supabase_functions.http_request('https://uwysmihmfdoftvsvyqad.supabase.co/functions/v1/send-push', 'POST', '{"Content-Type":"application/json"}', '{}', '5000');

    DROP TRIGGER IF EXISTS on_profile_created ON public.profiles;
    CREATE TRIGGER on_profile_created AFTER INSERT ON public.profiles FOR EACH ROW
      EXECUTE FUNCTION supabase_functions.http_request('https://uwysmihmfdoftvsvyqad.supabase.co/functions/v1/fetch-results', 'POST', '{"Content-type":"application/json","Authorization":"Bearer <YOUR_SERVICE_ROLE_KEY>"}', '{}', '4997');
  END IF;
END $$;

-- ----------------------------------------------------------------------------
-- 8. Row Level Security (RLS)
-- ----------------------------------------------------------------------------
ALTER TABLE public."DUCMC_exams_id" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."DUCMC_sessions_id" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.activity_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.alumni ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.app_updates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.certificate_templates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.certificates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.chat_rooms ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.club_expenses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.club_member_fees ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.committee_permissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.contests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.contributors ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.election_candidate_endorsements ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.election_candidates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.election_positions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.election_votes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.elections ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.feedback_votes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.feedbacks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.gallery ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.issued_certificates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.job_bookmarks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.jobs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.mentorship_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notice_bookmarks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notice_reactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.poll_options ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.poll_votes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.polls ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.resource_bookmarks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.resources ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.results ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subject_information ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subject_results ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.teachers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.weekly_digests ENABLE ROW LEVEL SECURITY;

-- ----------------------------------------------------------------------------
-- 9. RLS Policies (public & storage)
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "Anyone can read exams" ON "public"."DUCMC_exams_id";
CREATE POLICY "Anyone can read exams" ON "public"."DUCMC_exams_id" AS PERMISSIVE FOR SELECT TO public USING ((auth.role() = 'authenticated'::text));
DROP POLICY IF EXISTS "Enable public read access for DUCMC_exams_id" ON "public"."DUCMC_exams_id";
CREATE POLICY "Enable public read access for DUCMC_exams_id" ON "public"."DUCMC_exams_id" AS PERMISSIVE FOR SELECT TO public USING (true);
DROP POLICY IF EXISTS "Enable write access for DUCMC_exams_id" ON "public"."DUCMC_exams_id";
CREATE POLICY "Enable write access for DUCMC_exams_id" ON "public"."DUCMC_exams_id" AS PERMISSIVE FOR ALL TO authenticated USING (has_committee_permission('can_manage_results'::text)) WITH CHECK (has_committee_permission('can_manage_results'::text));
DROP POLICY IF EXISTS "Anyone can read sessions" ON "public"."DUCMC_sessions_id";
CREATE POLICY "Anyone can read sessions" ON "public"."DUCMC_sessions_id" AS PERMISSIVE FOR SELECT TO public USING ((auth.role() = 'authenticated'::text));
DROP POLICY IF EXISTS "Enable public read access for DUCMC_sessions_id" ON "public"."DUCMC_sessions_id";
CREATE POLICY "Enable public read access for DUCMC_sessions_id" ON "public"."DUCMC_sessions_id" AS PERMISSIVE FOR SELECT TO public USING (true);
DROP POLICY IF EXISTS "Enable write access for DUCMC_sessions_id" ON "public"."DUCMC_sessions_id";
CREATE POLICY "Enable write access for DUCMC_sessions_id" ON "public"."DUCMC_sessions_id" AS PERMISSIVE FOR ALL TO authenticated USING (has_committee_permission('can_manage_results'::text)) WITH CHECK (has_committee_permission('can_manage_results'::text));
DROP POLICY IF EXISTS "Admins can read activity logs" ON "public".activity_logs;
CREATE POLICY "Admins can read activity logs" ON "public".activity_logs AS PERMISSIVE FOR SELECT TO authenticated USING ((EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND ((profiles.role = 'superuser'::user_role) OR (profiles.designation = ANY (ARRAY['President'::text, 'Vice President'::text])))))));
DROP POLICY IF EXISTS "Authenticated users can insert logs" ON "public".activity_logs;
CREATE POLICY "Authenticated users can insert logs" ON "public".activity_logs AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK ((auth.uid() IS NOT NULL));
DROP POLICY IF EXISTS "Committee can insert own activity_logs" ON "public".activity_logs;
CREATE POLICY "Committee can insert own activity_logs" ON "public".activity_logs AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (((auth.uid() = user_id) AND is_club_admin()));
DROP POLICY IF EXISTS "Committee can read activity_logs" ON "public".activity_logs;
CREATE POLICY "Committee can read activity_logs" ON "public".activity_logs AS PERMISSIVE FOR SELECT TO authenticated USING (is_club_admin());
DROP POLICY IF EXISTS "Alumni deletable by committee" ON "public".alumni;
CREATE POLICY "Alumni deletable by committee" ON "public".alumni AS PERMISSIVE FOR DELETE TO authenticated USING ((auth.uid() IN ( SELECT profiles.id
   FROM profiles
  WHERE (profiles.role = ANY (ARRAY['committee'::user_role, 'superuser'::user_role])))));
DROP POLICY IF EXISTS "Alumni insertable by committee" ON "public".alumni;
CREATE POLICY "Alumni insertable by committee" ON "public".alumni AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK ((auth.uid() IN ( SELECT profiles.id
   FROM profiles
  WHERE (profiles.role = ANY (ARRAY['committee'::user_role, 'superuser'::user_role])))));
DROP POLICY IF EXISTS "Alumni readable by authenticated users" ON "public".alumni;
CREATE POLICY "Alumni readable by authenticated users" ON "public".alumni AS PERMISSIVE FOR SELECT TO authenticated USING (((is_approved = true) OR (is_visible = true) OR (auth.uid() IN ( SELECT profiles.id
   FROM profiles
  WHERE (profiles.role = ANY (ARRAY['committee'::user_role, 'superuser'::user_role]))))));
DROP POLICY IF EXISTS "Alumni updatable by committee" ON "public".alumni;
CREATE POLICY "Alumni updatable by committee" ON "public".alumni AS PERMISSIVE FOR UPDATE TO authenticated USING ((auth.uid() IN ( SELECT profiles.id
   FROM profiles
  WHERE (profiles.role = ANY (ARRAY['committee'::user_role, 'superuser'::user_role])))));
DROP POLICY IF EXISTS "Enable delete for app_updates" ON "public".app_updates;
CREATE POLICY "Enable delete for app_updates" ON "public".app_updates AS PERMISSIVE FOR DELETE TO public USING (((auth.role() = 'service_role'::text) OR (( SELECT profiles.role
   FROM profiles
  WHERE (profiles.id = auth.uid())) = 'superuser'::user_role)));
DROP POLICY IF EXISTS "Enable insert for app_updates" ON "public".app_updates;
CREATE POLICY "Enable insert for app_updates" ON "public".app_updates AS PERMISSIVE FOR INSERT TO public WITH CHECK (((auth.role() = 'service_role'::text) OR (( SELECT profiles.role
   FROM profiles
  WHERE (profiles.id = auth.uid())) = 'superuser'::user_role)));
DROP POLICY IF EXISTS "Enable public select for app_updates" ON "public".app_updates;
CREATE POLICY "Enable public select for app_updates" ON "public".app_updates AS PERMISSIVE FOR SELECT TO public USING (true);
DROP POLICY IF EXISTS "Enable superuser delete for app_updates" ON "public".app_updates;
CREATE POLICY "Enable superuser delete for app_updates" ON "public".app_updates AS PERMISSIVE FOR DELETE TO public USING ((( SELECT profiles.role
   FROM profiles
  WHERE (profiles.id = auth.uid())) = 'superuser'::user_role));
DROP POLICY IF EXISTS "Enable superuser insert for app_updates" ON "public".app_updates;
CREATE POLICY "Enable superuser insert for app_updates" ON "public".app_updates AS PERMISSIVE FOR INSERT TO public WITH CHECK ((( SELECT profiles.role
   FROM profiles
  WHERE (profiles.id = auth.uid())) = 'superuser'::user_role));
DROP POLICY IF EXISTS "Enable superuser update for app_updates" ON "public".app_updates;
CREATE POLICY "Enable superuser update for app_updates" ON "public".app_updates AS PERMISSIVE FOR UPDATE TO public USING ((( SELECT profiles.role
   FROM profiles
  WHERE (profiles.id = auth.uid())) = 'superuser'::user_role));
DROP POLICY IF EXISTS "Enable update for app_updates" ON "public".app_updates;
CREATE POLICY "Enable update for app_updates" ON "public".app_updates AS PERMISSIVE FOR UPDATE TO public USING (((auth.role() = 'service_role'::text) OR (( SELECT profiles.role
   FROM profiles
  WHERE (profiles.id = auth.uid())) = 'superuser'::user_role)));
DROP POLICY IF EXISTS "Admins can manage certificate templates" ON "public".certificate_templates;
CREATE POLICY "Admins can manage certificate templates" ON "public".certificate_templates AS PERMISSIVE FOR ALL TO public USING ((EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND (profiles.role = ANY (ARRAY['superuser'::user_role, 'committee'::user_role]))))));
DROP POLICY IF EXISTS "Admins manage certificate_templates" ON "public".certificate_templates;
CREATE POLICY "Admins manage certificate_templates" ON "public".certificate_templates AS PERMISSIVE FOR ALL TO authenticated USING (is_club_admin()) WITH CHECK (is_club_admin());
DROP POLICY IF EXISTS "Authenticated users read certificate_templates" ON "public".certificate_templates;
CREATE POLICY "Authenticated users read certificate_templates" ON "public".certificate_templates AS PERMISSIVE FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Admins can delete certificates" ON "public".certificates;
CREATE POLICY "Admins can delete certificates" ON "public".certificates AS PERMISSIVE FOR DELETE TO authenticated USING ((EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND ((profiles.role = 'superuser'::user_role) OR (profiles.designation = 'President'::text) OR (profiles.designation = 'Vice President'::text))))));
DROP POLICY IF EXISTS "Admins manage certificates" ON "public".certificates;
CREATE POLICY "Admins manage certificates" ON "public".certificates AS PERMISSIVE FOR ALL TO authenticated USING (is_club_admin()) WITH CHECK (is_club_admin());
DROP POLICY IF EXISTS "Authenticated users read certificates" ON "public".certificates;
CREATE POLICY "Authenticated users read certificates" ON "public".certificates AS PERMISSIVE FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Only President/VP/Admin can generate certificates" ON "public".certificates;
CREATE POLICY "Only President/VP/Admin can generate certificates" ON "public".certificates AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK ((EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND ((profiles.role = 'superuser'::user_role) OR (profiles.designation = 'President'::text) OR (profiles.designation = 'Vice President'::text))))));
DROP POLICY IF EXISTS "Users can view their own certificates, or admins view all" ON "public".certificates;
CREATE POLICY "Users can view their own certificates, or admins view all" ON "public".certificates AS PERMISSIVE FOR SELECT TO authenticated USING (((generated_at >= (now() - '3 days'::interval)) AND ((user_id = auth.uid()) OR (EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND ((profiles.role = 'superuser'::user_role) OR (profiles.designation = 'President'::text) OR (profiles.designation = 'Vice President'::text))))))));
DROP POLICY IF EXISTS "Committee room visible to authorized only" ON "public".chat_rooms;
CREATE POLICY "Committee room visible to authorized only" ON "public".chat_rooms AS PERMISSIVE FOR SELECT TO public USING (((type = 'committee'::text) AND (EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND (profiles.role = ANY (ARRAY['committee'::user_role, 'superuser'::user_role])))))));
DROP POLICY IF EXISTS "Public rooms visible to all" ON "public".chat_rooms;
CREATE POLICY "Public rooms visible to all" ON "public".chat_rooms AS PERMISSIVE FOR SELECT TO public USING ((type = ANY (ARRAY['general'::text, 'problem_solving'::text])));
DROP POLICY IF EXISTS "Accounting admins can manage club_expenses" ON "public".club_expenses;
CREATE POLICY "Accounting admins can manage club_expenses" ON "public".club_expenses AS PERMISSIVE FOR ALL TO authenticated USING (has_committee_permission('can_manage_accounting'::text)) WITH CHECK (has_committee_permission('can_manage_accounting'::text));
DROP POLICY IF EXISTS "Admins can perform all write actions on club_expenses" ON "public".club_expenses;
CREATE POLICY "Admins can perform all write actions on club_expenses" ON "public".club_expenses AS PERMISSIVE FOR ALL TO authenticated USING (is_club_admin()) WITH CHECK (is_club_admin());
DROP POLICY IF EXISTS "Anyone authenticated can view club_expenses" ON "public".club_expenses;
CREATE POLICY "Anyone authenticated can view club_expenses" ON "public".club_expenses AS PERMISSIVE FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Authenticated users can view club_expenses" ON "public".club_expenses;
CREATE POLICY "Authenticated users can view club_expenses" ON "public".club_expenses AS PERMISSIVE FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Accounting admins can manage club_member_fees" ON "public".club_member_fees;
CREATE POLICY "Accounting admins can manage club_member_fees" ON "public".club_member_fees AS PERMISSIVE FOR ALL TO authenticated USING (has_committee_permission('can_manage_accounting'::text)) WITH CHECK (has_committee_permission('can_manage_accounting'::text));
DROP POLICY IF EXISTS "Admins can perform all write actions on club_member_fees" ON "public".club_member_fees;
CREATE POLICY "Admins can perform all write actions on club_member_fees" ON "public".club_member_fees AS PERMISSIVE FOR ALL TO authenticated USING (is_club_admin()) WITH CHECK (is_club_admin());
DROP POLICY IF EXISTS "Anyone authenticated can view club_member_fees" ON "public".club_member_fees;
CREATE POLICY "Anyone authenticated can view club_member_fees" ON "public".club_member_fees AS PERMISSIVE FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Authenticated users can view club_member_fees" ON "public".club_member_fees;
CREATE POLICY "Authenticated users can view club_member_fees" ON "public".club_member_fees AS PERMISSIVE FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Allow authenticated read permissions" ON "public".committee_permissions;
CREATE POLICY "Allow authenticated read permissions" ON "public".committee_permissions AS PERMISSIVE FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Allow superuser write access" ON "public".committee_permissions;
CREATE POLICY "Allow superuser write access" ON "public".committee_permissions AS PERMISSIVE FOR ALL TO authenticated USING ((EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND ((profiles.role = 'superuser'::user_role) OR (profiles.designation = ANY (ARRAY['President'::text, 'Vice President'::text]))))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND ((profiles.role = 'superuser'::user_role) OR (profiles.designation = ANY (ARRAY['President'::text, 'Vice President'::text])))))));
DROP POLICY IF EXISTS "Committee can read permissions" ON "public".committee_permissions;
CREATE POLICY "Committee can read permissions" ON "public".committee_permissions AS PERMISSIVE FOR SELECT TO authenticated USING (((auth.uid() = user_id) OR is_club_admin()));
DROP POLICY IF EXISTS "Superusers and Presidents manage permissions" ON "public".committee_permissions;
CREATE POLICY "Superusers and Presidents manage permissions" ON "public".committee_permissions AS PERMISSIVE FOR ALL TO authenticated USING ((is_superuser() OR (EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND (profiles.designation = ANY (ARRAY['President'::text, 'Vice President'::text]))))))) WITH CHECK ((is_superuser() OR (EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND (profiles.designation = ANY (ARRAY['President'::text, 'Vice President'::text])))))));
DROP POLICY IF EXISTS "Enable public delete for contests" ON "public".contests;
CREATE POLICY "Enable public delete for contests" ON "public".contests AS PERMISSIVE FOR DELETE TO public USING (true);
DROP POLICY IF EXISTS "Enable public insert for contests" ON "public".contests;
CREATE POLICY "Enable public insert for contests" ON "public".contests AS PERMISSIVE FOR INSERT TO public WITH CHECK (true);
DROP POLICY IF EXISTS "Enable public read access for contests" ON "public".contests;
CREATE POLICY "Enable public read access for contests" ON "public".contests AS PERMISSIVE FOR SELECT TO public USING (true);
DROP POLICY IF EXISTS "Enable public update for contests" ON "public".contests;
CREATE POLICY "Enable public update for contests" ON "public".contests AS PERMISSIVE FOR UPDATE TO public USING (true) WITH CHECK (true);
DROP POLICY IF EXISTS "Admins can delete contributors" ON "public".contributors;
CREATE POLICY "Admins can delete contributors" ON "public".contributors AS PERMISSIVE FOR DELETE TO public USING (is_club_admin_v2());
DROP POLICY IF EXISTS "Admins can insert contributors" ON "public".contributors;
CREATE POLICY "Admins can insert contributors" ON "public".contributors AS PERMISSIVE FOR INSERT TO public WITH CHECK (is_club_admin_v2());
DROP POLICY IF EXISTS "Admins can update contributors" ON "public".contributors;
CREATE POLICY "Admins can update contributors" ON "public".contributors AS PERMISSIVE FOR UPDATE TO public USING (is_club_admin_v2()) WITH CHECK (is_club_admin_v2());
DROP POLICY IF EXISTS "Enable public read access for contributors" ON "public".contributors;
CREATE POLICY "Enable public read access for contributors" ON "public".contributors AS PERMISSIVE FOR SELECT TO public USING (true);
DROP POLICY IF EXISTS "All members can view endorsements" ON "public".election_candidate_endorsements;
CREATE POLICY "All members can view endorsements" ON "public".election_candidate_endorsements AS PERMISSIVE FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Authenticated users read endorsements" ON "public".election_candidate_endorsements;
CREATE POLICY "Authenticated users read endorsements" ON "public".election_candidate_endorsements AS PERMISSIVE FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Members can endorse candidates" ON "public".election_candidate_endorsements;
CREATE POLICY "Members can endorse candidates" ON "public".election_candidate_endorsements AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK ((auth.uid() = endorser_id));
DROP POLICY IF EXISTS "Members can remove endorsements" ON "public".election_candidate_endorsements;
CREATE POLICY "Members can remove endorsements" ON "public".election_candidate_endorsements AS PERMISSIVE FOR DELETE TO authenticated USING ((auth.uid() = endorser_id));
DROP POLICY IF EXISTS "Users manage own endorsements" ON "public".election_candidate_endorsements;
CREATE POLICY "Users manage own endorsements" ON "public".election_candidate_endorsements AS PERMISSIVE FOR ALL TO authenticated USING ((auth.uid() = endorser_id)) WITH CHECK ((auth.uid() = endorser_id));
DROP POLICY IF EXISTS "Admins can manage candidates" ON "public".election_candidates;
CREATE POLICY "Admins can manage candidates" ON "public".election_candidates AS PERMISSIVE FOR ALL TO authenticated USING ((EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND (profiles.role = ANY (ARRAY['superuser'::user_role, 'committee'::user_role]))))));
DROP POLICY IF EXISTS "Admins can update candidates" ON "public".election_candidates;
CREATE POLICY "Admins can update candidates" ON "public".election_candidates AS PERMISSIVE FOR UPDATE TO public USING ((EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND (profiles.role = ANY (ARRAY['superuser'::user_role, 'committee'::user_role]))))));
DROP POLICY IF EXISTS "All members can view candidates" ON "public".election_candidates;
CREATE POLICY "All members can view candidates" ON "public".election_candidates AS PERMISSIVE FOR SELECT TO public USING (true);
DROP POLICY IF EXISTS "Authenticated users read election_candidates" ON "public".election_candidates;
CREATE POLICY "Authenticated users read election_candidates" ON "public".election_candidates AS PERMISSIVE FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Governance admins delete candidates" ON "public".election_candidates;
CREATE POLICY "Governance admins delete candidates" ON "public".election_candidates AS PERMISSIVE FOR DELETE TO authenticated USING (has_committee_permission('can_manage_governance'::text));
DROP POLICY IF EXISTS "Governance admins manage candidates" ON "public".election_candidates;
CREATE POLICY "Governance admins manage candidates" ON "public".election_candidates AS PERMISSIVE FOR UPDATE TO authenticated USING (has_committee_permission('can_manage_governance'::text)) WITH CHECK (has_committee_permission('can_manage_governance'::text));
DROP POLICY IF EXISTS "Members can declare their candidacy" ON "public".election_candidates;
CREATE POLICY "Members can declare their candidacy" ON "public".election_candidates AS PERMISSIVE FOR INSERT TO public WITH CHECK ((auth.uid() = candidate_id));
DROP POLICY IF EXISTS "Users apply for candidacy" ON "public".election_candidates;
CREATE POLICY "Users apply for candidacy" ON "public".election_candidates AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (((auth.uid() = candidate_id) OR has_committee_permission('can_manage_governance'::text)));
DROP POLICY IF EXISTS "Admins can manage positions" ON "public".election_positions;
CREATE POLICY "Admins can manage positions" ON "public".election_positions AS PERMISSIVE FOR ALL TO authenticated USING ((EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND (profiles.role = ANY (ARRAY['superuser'::user_role, 'committee'::user_role]))))));
DROP POLICY IF EXISTS "All members can view positions" ON "public".election_positions;
CREATE POLICY "All members can view positions" ON "public".election_positions AS PERMISSIVE FOR SELECT TO public USING (true);
DROP POLICY IF EXISTS "Authenticated users read election_positions" ON "public".election_positions;
CREATE POLICY "Authenticated users read election_positions" ON "public".election_positions AS PERMISSIVE FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Governance admins manage election_positions" ON "public".election_positions;
CREATE POLICY "Governance admins manage election_positions" ON "public".election_positions AS PERMISSIVE FOR ALL TO authenticated USING (has_committee_permission('can_manage_governance'::text)) WITH CHECK (has_committee_permission('can_manage_governance'::text));
DROP POLICY IF EXISTS "Admins can view all votes" ON "public".election_votes;
CREATE POLICY "Admins can view all votes" ON "public".election_votes AS PERMISSIVE FOR SELECT TO public USING ((EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND (profiles.role = ANY (ARRAY['superuser'::user_role, 'committee'::user_role]))))));
DROP POLICY IF EXISTS "Members can insert vote" ON "public".election_votes;
CREATE POLICY "Members can insert vote" ON "public".election_votes AS PERMISSIVE FOR INSERT TO public WITH CHECK ((auth.uid() = voter_id));
DROP POLICY IF EXISTS "Members can view their own vote" ON "public".election_votes;
CREATE POLICY "Members can view their own vote" ON "public".election_votes AS PERMISSIVE FOR SELECT TO public USING ((auth.uid() = voter_id));
DROP POLICY IF EXISTS "Users cast own election_votes" ON "public".election_votes;
CREATE POLICY "Users cast own election_votes" ON "public".election_votes AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK ((auth.uid() = voter_id));
DROP POLICY IF EXISTS "Users read own election_votes" ON "public".election_votes;
CREATE POLICY "Users read own election_votes" ON "public".election_votes AS PERMISSIVE FOR SELECT TO authenticated USING (((auth.uid() = voter_id) OR has_committee_permission('can_manage_governance'::text)));
DROP POLICY IF EXISTS "Admins can manage elections" ON "public".elections;
CREATE POLICY "Admins can manage elections" ON "public".elections AS PERMISSIVE FOR ALL TO public USING ((EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND (profiles.role = ANY (ARRAY['superuser'::user_role, 'committee'::user_role]))))));
DROP POLICY IF EXISTS "All members can view elections" ON "public".elections;
CREATE POLICY "All members can view elections" ON "public".elections AS PERMISSIVE FOR SELECT TO public USING (true);
DROP POLICY IF EXISTS "Authenticated users read elections" ON "public".elections;
CREATE POLICY "Authenticated users read elections" ON "public".elections AS PERMISSIVE FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Governance admins manage elections" ON "public".elections;
CREATE POLICY "Governance admins manage elections" ON "public".elections AS PERMISSIVE FOR ALL TO authenticated USING (has_committee_permission('can_manage_governance'::text)) WITH CHECK (has_committee_permission('can_manage_governance'::text));
DROP POLICY IF EXISTS "Users can manage their own votes" ON "public".feedback_votes;
CREATE POLICY "Users can manage their own votes" ON "public".feedback_votes AS PERMISSIVE FOR ALL TO public USING ((auth.uid() = user_id));
DROP POLICY IF EXISTS "Admins delete feedbacks" ON "public".feedbacks;
CREATE POLICY "Admins delete feedbacks" ON "public".feedbacks AS PERMISSIVE FOR DELETE TO authenticated USING (is_club_admin());
DROP POLICY IF EXISTS "Admins read and delete feedbacks" ON "public".feedbacks;
CREATE POLICY "Admins read and delete feedbacks" ON "public".feedbacks AS PERMISSIVE FOR SELECT TO authenticated USING (((auth.uid() = user_id) OR is_club_admin()));
DROP POLICY IF EXISTS "Enable public insert for feedbacks" ON "public".feedbacks;
CREATE POLICY "Enable public insert for feedbacks" ON "public".feedbacks AS PERMISSIVE FOR INSERT TO public WITH CHECK (true);
DROP POLICY IF EXISTS "Enable superuser select for feedbacks" ON "public".feedbacks;
CREATE POLICY "Enable superuser select for feedbacks" ON "public".feedbacks AS PERMISSIVE FOR SELECT TO public USING ((( SELECT profiles.role
   FROM profiles
  WHERE (profiles.id = auth.uid())) = 'superuser'::user_role));
DROP POLICY IF EXISTS "Users submit own feedback" ON "public".feedbacks;
CREATE POLICY "Users submit own feedback" ON "public".feedbacks AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (((user_id IS NULL) OR (auth.uid() = user_id)));
DROP POLICY IF EXISTS "Enable public delete for gallery" ON "public".gallery;
CREATE POLICY "Enable public delete for gallery" ON "public".gallery AS PERMISSIVE FOR DELETE TO public USING (true);
DROP POLICY IF EXISTS "Enable public insert for gallery" ON "public".gallery;
CREATE POLICY "Enable public insert for gallery" ON "public".gallery AS PERMISSIVE FOR INSERT TO public WITH CHECK (true);
DROP POLICY IF EXISTS "Enable public read access for gallery" ON "public".gallery;
CREATE POLICY "Enable public read access for gallery" ON "public".gallery AS PERMISSIVE FOR SELECT TO public USING (true);
DROP POLICY IF EXISTS "Enable public update for gallery" ON "public".gallery;
CREATE POLICY "Enable public update for gallery" ON "public".gallery AS PERMISSIVE FOR UPDATE TO public USING (true) WITH CHECK (true);
DROP POLICY IF EXISTS "Admins can issue certificates" ON "public".issued_certificates;
CREATE POLICY "Admins can issue certificates" ON "public".issued_certificates AS PERMISSIVE FOR INSERT TO public WITH CHECK ((EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND (profiles.role = ANY (ARRAY['superuser'::user_role, 'committee'::user_role]))))));
DROP POLICY IF EXISTS "Admins manage issued_certificates" ON "public".issued_certificates;
CREATE POLICY "Admins manage issued_certificates" ON "public".issued_certificates AS PERMISSIVE FOR ALL TO authenticated USING (is_club_admin()) WITH CHECK (is_club_admin());
DROP POLICY IF EXISTS "Authenticated users read issued_certificates" ON "public".issued_certificates;
CREATE POLICY "Authenticated users read issued_certificates" ON "public".issued_certificates AS PERMISSIVE FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Users can view their own certificates" ON "public".issued_certificates;
CREATE POLICY "Users can view their own certificates" ON "public".issued_certificates AS PERMISSIVE FOR SELECT TO public USING ((auth.uid() = recipient_user_id));
DROP POLICY IF EXISTS "Users can manage their own job bookmarks" ON "public".job_bookmarks;
CREATE POLICY "Users can manage their own job bookmarks" ON "public".job_bookmarks AS PERMISSIVE FOR ALL TO public USING ((auth.uid() = user_id));
DROP POLICY IF EXISTS "Users manage own job_bookmarks" ON "public".job_bookmarks;
CREATE POLICY "Users manage own job_bookmarks" ON "public".job_bookmarks AS PERMISSIVE FOR ALL TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));
DROP POLICY IF EXISTS "Enable public delete for jobs" ON "public".jobs;
CREATE POLICY "Enable public delete for jobs" ON "public".jobs AS PERMISSIVE FOR DELETE TO public USING (true);
DROP POLICY IF EXISTS "Enable public insert for jobs" ON "public".jobs;
CREATE POLICY "Enable public insert for jobs" ON "public".jobs AS PERMISSIVE FOR INSERT TO public WITH CHECK (true);
DROP POLICY IF EXISTS "Enable public read access for jobs" ON "public".jobs;
CREATE POLICY "Enable public read access for jobs" ON "public".jobs AS PERMISSIVE FOR SELECT TO public USING (true);
DROP POLICY IF EXISTS "Enable public update for jobs" ON "public".jobs;
CREATE POLICY "Enable public update for jobs" ON "public".jobs AS PERMISSIVE FOR UPDATE TO public USING (true) WITH CHECK (true);
DROP POLICY IF EXISTS "Students can create and view their mentorship requests" ON "public".mentorship_requests;
CREATE POLICY "Students can create and view their mentorship requests" ON "public".mentorship_requests AS PERMISSIVE FOR ALL TO public USING ((auth.uid() = student_id));
DROP POLICY IF EXISTS "Students create mentorship_requests" ON "public".mentorship_requests;
CREATE POLICY "Students create mentorship_requests" ON "public".mentorship_requests AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK ((auth.uid() = student_id));
DROP POLICY IF EXISTS "Users read own mentorship_requests" ON "public".mentorship_requests;
CREATE POLICY "Users read own mentorship_requests" ON "public".mentorship_requests AS PERMISSIVE FOR SELECT TO authenticated USING (((auth.uid() = student_id) OR (auth.uid() = alumni_id) OR is_club_admin()));
DROP POLICY IF EXISTS "Users can read accessible messages" ON "public".messages;
CREATE POLICY "Users can read accessible messages" ON "public".messages AS PERMISSIVE FOR SELECT TO public USING ((EXISTS ( SELECT 1
   FROM chat_rooms
  WHERE (chat_rooms.id = messages.room_id))));
DROP POLICY IF EXISTS "Users can send messages" ON "public".messages;
CREATE POLICY "Users can send messages" ON "public".messages AS PERMISSIVE FOR INSERT TO public WITH CHECK ((EXISTS ( SELECT 1
   FROM chat_rooms
  WHERE (chat_rooms.id = messages.room_id))));
DROP POLICY IF EXISTS "Users can manage their own notice bookmarks" ON "public".notice_bookmarks;
CREATE POLICY "Users can manage their own notice bookmarks" ON "public".notice_bookmarks AS PERMISSIVE FOR ALL TO public USING ((auth.uid() = user_id));
DROP POLICY IF EXISTS "Users manage own notice_bookmarks" ON "public".notice_bookmarks;
CREATE POLICY "Users manage own notice_bookmarks" ON "public".notice_bookmarks AS PERMISSIVE FOR ALL TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));
DROP POLICY IF EXISTS "Authenticated users read notice_reactions" ON "public".notice_reactions;
CREATE POLICY "Authenticated users read notice_reactions" ON "public".notice_reactions AS PERMISSIVE FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Users can manage their own notice reactions" ON "public".notice_reactions;
CREATE POLICY "Users can manage their own notice reactions" ON "public".notice_reactions AS PERMISSIVE FOR ALL TO public USING ((auth.uid() = user_id));
DROP POLICY IF EXISTS "Users can view all notice reactions" ON "public".notice_reactions;
CREATE POLICY "Users can view all notice reactions" ON "public".notice_reactions AS PERMISSIVE FOR SELECT TO public USING (true);
DROP POLICY IF EXISTS "Users manage own notice_reactions" ON "public".notice_reactions;
CREATE POLICY "Users manage own notice_reactions" ON "public".notice_reactions AS PERMISSIVE FOR ALL TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));
DROP POLICY IF EXISTS "Enable public delete for notices" ON "public".notices;
CREATE POLICY "Enable public delete for notices" ON "public".notices AS PERMISSIVE FOR DELETE TO public USING (true);
DROP POLICY IF EXISTS "Enable public insert for notices" ON "public".notices;
CREATE POLICY "Enable public insert for notices" ON "public".notices AS PERMISSIVE FOR INSERT TO public WITH CHECK (true);
DROP POLICY IF EXISTS "Enable public read access for notices" ON "public".notices;
CREATE POLICY "Enable public read access for notices" ON "public".notices AS PERMISSIVE FOR SELECT TO public USING (true);
DROP POLICY IF EXISTS "Enable public update for notices" ON "public".notices;
CREATE POLICY "Enable public update for notices" ON "public".notices AS PERMISSIVE FOR UPDATE TO public USING (true) WITH CHECK (true);
DROP POLICY IF EXISTS "Admins can manage poll options" ON "public".poll_options;
CREATE POLICY "Admins can manage poll options" ON "public".poll_options AS PERMISSIVE FOR ALL TO public USING ((EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND (profiles.role = ANY (ARRAY['superuser'::user_role, 'committee'::user_role]))))));
DROP POLICY IF EXISTS "All members can view poll options" ON "public".poll_options;
CREATE POLICY "All members can view poll options" ON "public".poll_options AS PERMISSIVE FOR SELECT TO public USING (true);
DROP POLICY IF EXISTS "Authenticated users read poll_options" ON "public".poll_options;
CREATE POLICY "Authenticated users read poll_options" ON "public".poll_options AS PERMISSIVE FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Governance admins manage poll_options" ON "public".poll_options;
CREATE POLICY "Governance admins manage poll_options" ON "public".poll_options AS PERMISSIVE FOR ALL TO authenticated USING (has_committee_permission('can_manage_governance'::text)) WITH CHECK (has_committee_permission('can_manage_governance'::text));
DROP POLICY IF EXISTS "Authenticated users read poll_votes" ON "public".poll_votes;
CREATE POLICY "Authenticated users read poll_votes" ON "public".poll_votes AS PERMISSIVE FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Members can insert their own vote" ON "public".poll_votes;
CREATE POLICY "Members can insert their own vote" ON "public".poll_votes AS PERMISSIVE FOR INSERT TO public WITH CHECK ((auth.uid() = user_id));
DROP POLICY IF EXISTS "Members can view their own vote" ON "public".poll_votes;
CREATE POLICY "Members can view their own vote" ON "public".poll_votes AS PERMISSIVE FOR SELECT TO public USING ((auth.uid() = user_id));
DROP POLICY IF EXISTS "Users cast own poll vote once" ON "public".poll_votes;
CREATE POLICY "Users cast own poll vote once" ON "public".poll_votes AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK ((auth.uid() = user_id));
DROP POLICY IF EXISTS "Viewers of public polls or admins can see all votes" ON "public".poll_votes;
CREATE POLICY "Viewers of public polls or admins can see all votes" ON "public".poll_votes AS PERMISSIVE FOR SELECT TO public USING (((( SELECT polls.is_public
   FROM polls
  WHERE (polls.id = poll_votes.poll_id)) = true) OR (EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND (profiles.role = ANY (ARRAY['superuser'::user_role, 'committee'::user_role])))))));
DROP POLICY IF EXISTS "Admins can manage polls" ON "public".polls;
CREATE POLICY "Admins can manage polls" ON "public".polls AS PERMISSIVE FOR ALL TO public USING ((EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND (profiles.role = ANY (ARRAY['superuser'::user_role, 'committee'::user_role]))))));
DROP POLICY IF EXISTS "All members can view polls" ON "public".polls;
CREATE POLICY "All members can view polls" ON "public".polls AS PERMISSIVE FOR SELECT TO public USING (true);
DROP POLICY IF EXISTS "Authenticated users read polls" ON "public".polls;
CREATE POLICY "Authenticated users read polls" ON "public".polls AS PERMISSIVE FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Governance admins manage polls" ON "public".polls;
CREATE POLICY "Governance admins manage polls" ON "public".polls AS PERMISSIVE FOR ALL TO authenticated USING (has_committee_permission('can_manage_governance'::text)) WITH CHECK (has_committee_permission('can_manage_governance'::text));
DROP POLICY IF EXISTS "Enable public read access for profiles" ON "public".profiles;
CREATE POLICY "Enable public read access for profiles" ON "public".profiles AS PERMISSIVE FOR SELECT TO public USING (true);
DROP POLICY IF EXISTS "Superusers can delete profiles" ON "public".profiles;
CREATE POLICY "Superusers can delete profiles" ON "public".profiles AS PERMISSIVE FOR DELETE TO public USING ((( SELECT profiles_1.role
   FROM profiles profiles_1
  WHERE (profiles_1.id = auth.uid())) = 'superuser'::user_role));
DROP POLICY IF EXISTS "Users can insert their own profile" ON "public".profiles;
CREATE POLICY "Users can insert their own profile" ON "public".profiles AS PERMISSIVE FOR INSERT TO public WITH CHECK ((auth.uid() = id));
DROP POLICY IF EXISTS "Users can update own profile, Admins/Committee can update all" ON "public".profiles;
CREATE POLICY "Users can update own profile, Admins/Committee can update all" ON "public".profiles AS PERMISSIVE FOR UPDATE TO authenticated USING (((auth.uid() = id) OR (( SELECT profiles_1.role
   FROM profiles profiles_1
  WHERE (profiles_1.id = auth.uid())) = 'superuser'::user_role) OR ((( SELECT profiles_1.role
   FROM profiles profiles_1
  WHERE (profiles_1.id = auth.uid())) = 'committee'::user_role) AND (( SELECT committee_permissions.can_approve_members
   FROM committee_permissions
  WHERE (committee_permissions.user_id = auth.uid())) = true))));
DROP POLICY IF EXISTS "Users can manage their own bookmarks" ON "public".resource_bookmarks;
CREATE POLICY "Users can manage their own bookmarks" ON "public".resource_bookmarks AS PERMISSIVE FOR ALL TO public USING ((auth.uid() = user_id));
DROP POLICY IF EXISTS "Users manage own resource_bookmarks" ON "public".resource_bookmarks;
CREATE POLICY "Users manage own resource_bookmarks" ON "public".resource_bookmarks AS PERMISSIVE FOR ALL TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));
DROP POLICY IF EXISTS "Enable public delete for resources" ON "public".resources;
CREATE POLICY "Enable public delete for resources" ON "public".resources AS PERMISSIVE FOR DELETE TO public USING (true);
DROP POLICY IF EXISTS "Enable public insert for resources" ON "public".resources;
CREATE POLICY "Enable public insert for resources" ON "public".resources AS PERMISSIVE FOR INSERT TO public WITH CHECK (true);
DROP POLICY IF EXISTS "Enable public read access for resources" ON "public".resources;
CREATE POLICY "Enable public read access for resources" ON "public".resources AS PERMISSIVE FOR SELECT TO public USING (true);
DROP POLICY IF EXISTS "Enable public update for resources" ON "public".resources;
CREATE POLICY "Enable public update for resources" ON "public".resources AS PERMISSIVE FOR UPDATE TO public USING (true) WITH CHECK (true);
DROP POLICY IF EXISTS "Users can delete own results" ON "public".results;
CREATE POLICY "Users can delete own results" ON "public".results AS PERMISSIVE FOR DELETE TO public USING (((auth.uid() = user_id) OR (EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND (profiles.role = ANY (ARRAY['superuser'::user_role, 'committee'::user_role])))))));
DROP POLICY IF EXISTS "Users can insert own results" ON "public".results;
CREATE POLICY "Users can insert own results" ON "public".results AS PERMISSIVE FOR INSERT TO public WITH CHECK (((auth.uid() = user_id) OR (EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND (profiles.role = ANY (ARRAY['superuser'::user_role, 'committee'::user_role])))))));
DROP POLICY IF EXISTS "Users can select own or batch mate results" ON "public".results;
CREATE POLICY "Users can select own or batch mate results" ON "public".results AS PERMISSIVE FOR SELECT TO authenticated USING ((EXISTS ( SELECT 1
   FROM (profiles p1
     JOIN profiles p2 ON ((p2.id = results.user_id)))
  WHERE ((p1.id = auth.uid()) AND ((p1.role = ANY (ARRAY['superuser'::user_role, 'committee'::user_role])) OR (p1.session = p2.session))))));
DROP POLICY IF EXISTS "Users can update own results" ON "public".results;
CREATE POLICY "Users can update own results" ON "public".results AS PERMISSIVE FOR UPDATE TO public USING (((auth.uid() = user_id) OR (EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND (profiles.role = ANY (ARRAY['superuser'::user_role, 'committee'::user_role]))))))) WITH CHECK (((auth.uid() = user_id) OR (EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND (profiles.role = ANY (ARRAY['superuser'::user_role, 'committee'::user_role])))))));
DROP POLICY IF EXISTS "Allow public read access" ON "public".subject_information;
CREATE POLICY "Allow public read access" ON "public".subject_information AS PERMISSIVE FOR SELECT TO public USING (true);
DROP POLICY IF EXISTS "Allow write for authenticated users" ON "public".subject_information;
CREATE POLICY "Allow write for authenticated users" ON "public".subject_information AS PERMISSIVE FOR ALL TO authenticated USING (true) WITH CHECK (true);
DROP POLICY IF EXISTS "Users can delete own subject results" ON "public".subject_results;
CREATE POLICY "Users can delete own subject results" ON "public".subject_results AS PERMISSIVE FOR DELETE TO public USING ((EXISTS ( SELECT 1
   FROM results r
  WHERE ((r.id = subject_results.result_id) AND ((r.user_id = auth.uid()) OR (EXISTS ( SELECT 1
           FROM profiles
          WHERE ((profiles.id = auth.uid()) AND (profiles.role = ANY (ARRAY['superuser'::user_role, 'committee'::user_role]))))))))));
DROP POLICY IF EXISTS "Users can insert own subject results" ON "public".subject_results;
CREATE POLICY "Users can insert own subject results" ON "public".subject_results AS PERMISSIVE FOR INSERT TO public WITH CHECK ((EXISTS ( SELECT 1
   FROM results r
  WHERE ((r.id = subject_results.result_id) AND ((r.user_id = auth.uid()) OR (EXISTS ( SELECT 1
           FROM profiles
          WHERE ((profiles.id = auth.uid()) AND (profiles.role = ANY (ARRAY['superuser'::user_role, 'committee'::user_role]))))))))));
DROP POLICY IF EXISTS "Users can select own or batch mate subject results" ON "public".subject_results;
CREATE POLICY "Users can select own or batch mate subject results" ON "public".subject_results AS PERMISSIVE FOR SELECT TO authenticated USING ((EXISTS ( SELECT 1
   FROM ((results r
     JOIN profiles p1 ON ((p1.id = auth.uid())))
     JOIN profiles p2 ON ((p2.id = r.user_id)))
  WHERE ((r.id = subject_results.result_id) AND ((p1.role = ANY (ARRAY['superuser'::user_role, 'committee'::user_role])) OR (p1.session = p2.session))))));
DROP POLICY IF EXISTS "Users can update own subject results" ON "public".subject_results;
CREATE POLICY "Users can update own subject results" ON "public".subject_results AS PERMISSIVE FOR UPDATE TO public USING ((EXISTS ( SELECT 1
   FROM results r
  WHERE ((r.id = subject_results.result_id) AND ((r.user_id = auth.uid()) OR (EXISTS ( SELECT 1
           FROM profiles
          WHERE ((profiles.id = auth.uid()) AND (profiles.role = ANY (ARRAY['superuser'::user_role, 'committee'::user_role])))))))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM results r
  WHERE ((r.id = subject_results.result_id) AND ((r.user_id = auth.uid()) OR (EXISTS ( SELECT 1
           FROM profiles
          WHERE ((profiles.id = auth.uid()) AND (profiles.role = ANY (ARRAY['superuser'::user_role, 'committee'::user_role]))))))))));
DROP POLICY IF EXISTS "Enable delete for committee and superusers" ON "public".teachers;
CREATE POLICY "Enable delete for committee and superusers" ON "public".teachers AS PERMISSIVE FOR DELETE TO public USING ((( SELECT profiles.role
   FROM profiles
  WHERE (profiles.id = auth.uid())) <> 'member'::user_role));
DROP POLICY IF EXISTS "Enable insert for committee and superusers" ON "public".teachers;
CREATE POLICY "Enable insert for committee and superusers" ON "public".teachers AS PERMISSIVE FOR INSERT TO public WITH CHECK ((( SELECT profiles.role
   FROM profiles
  WHERE (profiles.id = auth.uid())) <> 'member'::user_role));
DROP POLICY IF EXISTS "Enable public read access for teachers" ON "public".teachers;
CREATE POLICY "Enable public read access for teachers" ON "public".teachers AS PERMISSIVE FOR SELECT TO public USING (((is_visible = true) OR (( SELECT profiles.role
   FROM profiles
  WHERE (profiles.id = auth.uid())) <> 'member'::user_role)));
DROP POLICY IF EXISTS "Enable update for committee and superusers" ON "public".teachers;
CREATE POLICY "Enable update for committee and superusers" ON "public".teachers AS PERMISSIVE FOR UPDATE TO public USING ((( SELECT profiles.role
   FROM profiles
  WHERE (profiles.id = auth.uid())) <> 'member'::user_role));
DROP POLICY IF EXISTS "Allow authenticated users to read weekly digests" ON "public".weekly_digests;
CREATE POLICY "Allow authenticated users to read weekly digests" ON "public".weekly_digests AS PERMISSIVE FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Allow authenticated users to delete gallery images" ON storage.objects;
CREATE POLICY "Allow authenticated users to delete gallery images" ON storage.objects AS PERMISSIVE FOR DELETE TO public USING (((bucket_id = 'gallery_images'::text) AND (auth.role() = 'authenticated'::text)));
DROP POLICY IF EXISTS "Allow authenticated users to delete notice images" ON storage.objects;
CREATE POLICY "Allow authenticated users to delete notice images" ON storage.objects AS PERMISSIVE FOR DELETE TO public USING (((bucket_id = 'notice_images'::text) AND (auth.role() = 'authenticated'::text)));
DROP POLICY IF EXISTS "Allow authenticated users to delete teacher images" ON storage.objects;
CREATE POLICY "Allow authenticated users to delete teacher images" ON storage.objects AS PERMISSIVE FOR DELETE TO public USING (((bucket_id = 'teacher_images'::text) AND (auth.role() = 'authenticated'::text)));
DROP POLICY IF EXISTS "Allow authenticated users to update gallery images" ON storage.objects;
CREATE POLICY "Allow authenticated users to update gallery images" ON storage.objects AS PERMISSIVE FOR UPDATE TO public USING (((bucket_id = 'gallery_images'::text) AND (auth.role() = 'authenticated'::text)));
DROP POLICY IF EXISTS "Allow authenticated users to update notice images" ON storage.objects;
CREATE POLICY "Allow authenticated users to update notice images" ON storage.objects AS PERMISSIVE FOR UPDATE TO public USING (((bucket_id = 'notice_images'::text) AND (auth.role() = 'authenticated'::text)));
DROP POLICY IF EXISTS "Allow authenticated users to update teacher images" ON storage.objects;
CREATE POLICY "Allow authenticated users to update teacher images" ON storage.objects AS PERMISSIVE FOR UPDATE TO public USING (((bucket_id = 'teacher_images'::text) AND (auth.role() = 'authenticated'::text)));
DROP POLICY IF EXISTS "Allow authenticated users to upload gallery images" ON storage.objects;
CREATE POLICY "Allow authenticated users to upload gallery images" ON storage.objects AS PERMISSIVE FOR INSERT TO public WITH CHECK (((bucket_id = 'gallery_images'::text) AND (auth.role() = 'authenticated'::text)));
DROP POLICY IF EXISTS "Allow authenticated users to upload notice images" ON storage.objects;
CREATE POLICY "Allow authenticated users to upload notice images" ON storage.objects AS PERMISSIVE FOR INSERT TO public WITH CHECK (((bucket_id = 'notice_images'::text) AND (auth.role() = 'authenticated'::text)));
DROP POLICY IF EXISTS "Allow authenticated users to upload teacher images" ON storage.objects;
CREATE POLICY "Allow authenticated users to upload teacher images" ON storage.objects AS PERMISSIVE FOR INSERT TO public WITH CHECK (((bucket_id = 'teacher_images'::text) AND (auth.role() = 'authenticated'::text)));
DROP POLICY IF EXISTS "Authenticated Upload" ON storage.objects;
CREATE POLICY "Authenticated Upload" ON storage.objects AS PERMISSIVE FOR INSERT TO public WITH CHECK ((bucket_id = 'profile_pictures'::text));
DROP POLICY IF EXISTS "Authenticated Upload Alumni" ON storage.objects;
CREATE POLICY "Authenticated Upload Alumni" ON storage.objects AS PERMISSIVE FOR INSERT TO public WITH CHECK ((bucket_id = 'alumni_images'::text));
DROP POLICY IF EXISTS "Give public access to gallery images" ON storage.objects;
CREATE POLICY "Give public access to gallery images" ON storage.objects AS PERMISSIVE FOR SELECT TO public USING ((bucket_id = 'gallery_images'::text));
DROP POLICY IF EXISTS "Give public access to notice images" ON storage.objects;
CREATE POLICY "Give public access to notice images" ON storage.objects AS PERMISSIVE FOR SELECT TO public USING ((bucket_id = 'notice_images'::text));
DROP POLICY IF EXISTS "Give public access to teacher images" ON storage.objects;
CREATE POLICY "Give public access to teacher images" ON storage.objects AS PERMISSIVE FOR SELECT TO public USING ((bucket_id = 'teacher_images'::text));
DROP POLICY IF EXISTS "Only President/VP/Admin can upload certificates" ON storage.objects;
CREATE POLICY "Only President/VP/Admin can upload certificates" ON storage.objects AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (((bucket_id = 'certificates'::text) AND (EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND ((profiles.role = 'superuser'::user_role) OR (profiles.designation = 'President'::text) OR (profiles.designation = 'Vice President'::text)))))));
DROP POLICY IF EXISTS "Public Access" ON storage.objects;
CREATE POLICY "Public Access" ON storage.objects AS PERMISSIVE FOR SELECT TO public USING ((bucket_id = 'profile_pictures'::text));
DROP POLICY IF EXISTS "Public Access Alumni" ON storage.objects;
CREATE POLICY "Public Access Alumni" ON storage.objects AS PERMISSIVE FOR SELECT TO public USING ((bucket_id = 'alumni_images'::text));
DROP POLICY IF EXISTS "Users can read own certificates or admins read all" ON storage.objects;
CREATE POLICY "Users can read own certificates or admins read all" ON storage.objects AS PERMISSIVE FOR SELECT TO authenticated USING (((bucket_id = 'certificates'::text) AND (((storage.foldername(name))[1] = (auth.uid())::text) OR (EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND ((profiles.role = 'superuser'::user_role) OR (profiles.designation = 'President'::text) OR (profiles.designation = 'Vice President'::text))))))));

-- ----------------------------------------------------------------------------
-- 10. Storage Buckets
-- ----------------------------------------------------------------------------
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES
    ('alumni_images', 'alumni_images', true, NULL, NULL),
    ('certificates', 'certificates', false, 10485760, ARRAY['application/pdf']),
    ('gallery_images', 'gallery_images', true, NULL, NULL),
    ('notice_images', 'notice_images', true, NULL, NULL),
    ('profile_pictures', 'profile_pictures', true, NULL, NULL),
    ('teacher_images', 'teacher_images', true, NULL, NULL)
ON CONFLICT (id) DO NOTHING;

-- ----------------------------------------------------------------------------
-- 11. Supabase Realtime Publications
-- ----------------------------------------------------------------------------
DO $$
DECLARE
    tbl TEXT;
BEGIN
    FOREACH tbl IN ARRAY ARRAY[
        'app_updates',
        'contests',
        'elections',
        'jobs',
        'messages',
        'notices',
        'polls'
    ]
    LOOP
        IF NOT EXISTS (
            SELECT 1 FROM pg_publication_tables
            WHERE pubname = 'supabase_realtime'
              AND schemaname = 'public'
              AND tablename = tbl
        ) THEN
            EXECUTE format('ALTER PUBLICATION supabase_realtime ADD TABLE public.%I', tbl);
        END IF;
    END LOOP;
END $$;

-- ----------------------------------------------------------------------------
-- 12. Scheduled Jobs (pg_cron)
-- ----------------------------------------------------------------------------
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
        IF NOT EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'weekly-digest-job') THEN
            PERFORM cron.schedule('weekly-digest-job', '0 14 * * 5', 'SELECT public.generate_weekly_digest();');
        END IF;
    END IF;
END $$;

-- ----------------------------------------------------------------------------
-- 13. Schema & Data API Grants
-- ----------------------------------------------------------------------------
GRANT USAGE ON SCHEMA public TO postgres, anon, authenticated, service_role;
GRANT ALL ON ALL TABLES IN SCHEMA public TO postgres, anon, authenticated, service_role;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO postgres, anon, authenticated, service_role;
GRANT ALL ON ALL FUNCTIONS IN SCHEMA public TO postgres, anon, authenticated, service_role;
