-- =======================================================
-- ShEC CSE - Database Update Script (Phase 4: Auto-Release)
-- =======================================================

-- 1. Ensure the app_updates table exists with all required columns
CREATE TABLE IF NOT EXISTS app_updates (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    version TEXT NOT NULL,
    build_number INT NOT NULL,
    download_url TEXT NOT NULL,
    release_notes TEXT DEFAULT '',
    is_major BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Ensure the is_major column exists even if table was created earlier
ALTER TABLE app_updates ADD COLUMN IF NOT EXISTS is_major BOOLEAN DEFAULT FALSE;

-- 2. Enable Row Level Security (RLS)
ALTER TABLE app_updates ENABLE ROW LEVEL SECURITY;

-- 3. Policies
-- Anyone (students, visitors, members) can read updates to check if a new version is available
DROP POLICY IF EXISTS "Enable public select for app_updates" ON app_updates;
CREATE POLICY "Enable public select for app_updates" 
ON app_updates FOR SELECT 
USING (true);

-- Allow service_role (GitHub Actions) or Superusers to publish updates
DROP POLICY IF EXISTS "Enable insert for app_updates" ON app_updates;
CREATE POLICY "Enable insert for app_updates" 
ON app_updates FOR INSERT 
WITH CHECK (
    auth.role() = 'service_role' 
    OR (SELECT role FROM profiles WHERE id = auth.uid()) = 'superuser'::user_role
);

-- Allow Superusers to update or delete update records
DROP POLICY IF EXISTS "Enable update for app_updates" ON app_updates;
CREATE POLICY "Enable update for app_updates" 
ON app_updates FOR UPDATE 
USING (
    auth.role() = 'service_role' 
    OR (SELECT role FROM profiles WHERE id = auth.uid()) = 'superuser'::user_role
);

DROP POLICY IF EXISTS "Enable delete for app_updates" ON app_updates;
CREATE POLICY "Enable delete for app_updates" 
ON app_updates FOR DELETE 
USING (
    auth.role() = 'service_role' 
    OR (SELECT role FROM profiles WHERE id = auth.uid()) = 'superuser'::user_role
);

-- 4. Enable Supabase Realtime for app_updates table
-- This allows all running apps to receive an instant push notification
-- the second GitHub Actions publishes a new release!
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables 
        WHERE pubname = 'supabase_realtime' AND tablename = 'app_updates'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE app_updates;
    END IF;
END $$;

