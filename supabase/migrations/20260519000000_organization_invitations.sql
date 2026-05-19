-- ============================================================================
-- Promote organizations to a first-class concept:
--   1. organization_invitations  — invite-by-email roster, mirrors election_voters
--   2. is_org_admin / is_org_member helpers (SECURITY DEFINER, RLS-safe)
--   3. on_auth_user_created trigger extended to auto-convert pending org
--      invitations into organization_members on signup
--   4. open_election extended to auto-populate election_voters from the
--      election's organization members, so org members vote automatically
--   5. organization_members policies allowing admins/owners to add/remove
-- ============================================================================

-- ---------------- organization_invitations ----------------
CREATE TABLE organization_invitations (
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  invited_email   TEXT NOT NULL,
  invited_by      UUID NOT NULL REFERENCES auth.users(id),
  role            TEXT NOT NULL DEFAULT 'member'
                       CHECK (role IN ('admin','member')),
  invited_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  accepted_at     TIMESTAMPTZ,
  PRIMARY KEY (organization_id, invited_email)
);

CREATE INDEX idx_org_invitations_email
  ON organization_invitations(LOWER(invited_email));

ALTER TABLE organization_invitations ENABLE ROW LEVEL SECURITY;

-- ---------------- Role helpers ----------------
CREATE OR REPLACE FUNCTION public.is_org_admin(p_org_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM organization_members
     WHERE organization_id = p_org_id
       AND user_id         = auth.uid()
       AND role IN ('owner', 'admin')
  );
$$;

CREATE OR REPLACE FUNCTION public.is_org_member(p_org_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM organization_members
     WHERE organization_id = p_org_id
       AND user_id         = auth.uid()
  );
$$;

GRANT EXECUTE ON FUNCTION public.is_org_admin(UUID)  TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_org_member(UUID) TO authenticated;

-- ---------------- organization_invitations policies ----------------
CREATE POLICY org_invitations_admin_read ON organization_invitations
  FOR SELECT TO authenticated
  USING (public.is_org_admin(organization_id));

CREATE POLICY org_invitations_admin_write ON organization_invitations
  FOR ALL TO authenticated
  USING      (public.is_org_admin(organization_id))
  WITH CHECK (public.is_org_admin(organization_id));

-- ---------------- organization_members admin policies ----------------
-- Owners/admins can add or remove members other than themselves.
CREATE POLICY org_members_admin_insert ON organization_members
  FOR INSERT TO authenticated
  WITH CHECK (public.is_org_admin(organization_id));

CREATE POLICY org_members_admin_delete ON organization_members
  FOR DELETE TO authenticated
  USING (public.is_org_admin(organization_id) AND user_id <> auth.uid());

-- ---------------- Extend on_auth_user_created trigger ----------------
-- Adds: convert pending org invitations into organization_members rows.
CREATE OR REPLACE FUNCTION public.link_invited_voter()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Existing: link election_voters by email
  UPDATE election_voters
     SET voter_id = NEW.id
   WHERE voter_id IS NULL
     AND LOWER(invited_email) = LOWER(NEW.email);

  -- Existing: create profile shell
  INSERT INTO profiles (id) VALUES (NEW.id)
    ON CONFLICT (id) DO NOTHING;

  -- New: convert pending org invitations into memberships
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

  RETURN NEW;
END;
$$;

-- ---------------- Extend open_election ----------------
-- When the organizer opens an election, all current org members are
-- automatically added to election_voters with their voter_id pre-linked.
-- Ad-hoc invites already on the roster are preserved.
CREATE OR REPLACE FUNCTION open_election(p_election_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_owner  UUID;
  v_status TEXT;
  v_org_id UUID;
BEGIN
  SELECT owner_id, status, organization_id
    INTO v_owner, v_status, v_org_id
    FROM elections WHERE id = p_election_id;

  IF v_owner IS NULL          THEN RAISE EXCEPTION 'election_not_found'; END IF;
  IF v_owner <> auth.uid()    THEN RAISE EXCEPTION 'not_owner';          END IF;
  IF v_status <> 'draft'      THEN RAISE EXCEPTION 'invalid_status';     END IF;

  -- Auto-add every org member to the voter roster.
  INSERT INTO election_voters (election_id, invited_email, voter_id)
  SELECT
    p_election_id,
    LOWER(au.email),
    om.user_id
    FROM organization_members om
    JOIN auth.users au ON au.id = om.user_id
   WHERE om.organization_id = v_org_id
     AND au.email IS NOT NULL
  ON CONFLICT (election_id, invited_email) DO UPDATE
    SET voter_id = EXCLUDED.voter_id;

  UPDATE elections SET status = 'open' WHERE id = p_election_id;

  INSERT INTO audit_logs (election_id, action, actor_id)
       VALUES (p_election_id, 'election_opened', auth.uid());

  RETURN jsonb_build_object('success', true);
END;
$$;
