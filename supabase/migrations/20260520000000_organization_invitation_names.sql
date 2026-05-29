-- Store display names on org invitations (from CSV / manual roster).
-- On signup, pre-fill profiles.name when the user had no name yet.

ALTER TABLE organization_invitations
  ADD COLUMN IF NOT EXISTS invited_name TEXT;

CREATE OR REPLACE FUNCTION public.link_invited_voter()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE election_voters
     SET voter_id = NEW.id
   WHERE voter_id IS NULL
     AND LOWER(invited_email) = LOWER(NEW.email);

  INSERT INTO profiles (id) VALUES (NEW.id)
    ON CONFLICT (id) DO NOTHING;

  INSERT INTO organization_members (organization_id, user_id, role)
  SELECT organization_id, NEW.id, role
    FROM organization_invitations
   WHERE accepted_at IS NULL
     AND LOWER(invited_email) = LOWER(NEW.email)
  ON CONFLICT (organization_id, user_id) DO NOTHING;

  UPDATE organization_invitations
     SET accepted_at = NOW()
   WHERE accepted_at IS NULL
     AND LOWER(invited_email) = LOWER(NEW.email);

  -- Apply roster name to empty profile shells.
  UPDATE profiles p
     SET name = oi.invited_name
    FROM organization_invitations oi
   WHERE p.id = NEW.id
     AND oi.invited_name IS NOT NULL
     AND TRIM(oi.invited_name) <> ''
     AND LOWER(oi.invited_email) = LOWER(NEW.email)
     AND (p.name IS NULL OR TRIM(p.name) = '');

  RETURN NEW;
END;
$$;
