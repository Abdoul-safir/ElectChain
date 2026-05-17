-- ============================================================================
-- Initial schema for the voting system pilot on Supabase.
-- Replaces the prior Firebase backend.
--
-- Vote integrity is enforced at the database level via:
--   1. UNIQUE(election_id, voter_id) on votes        -> physically blocks duplicates
--   2. cast_vote() SECURITY DEFINER function         -> atomic insert + counter + audit
--   3. RLS denying direct INSERT on votes            -> only cast_vote() can write
--   4. RLS denying SELECT on election_secrets        -> HMAC key never exposed
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ----------------------------------------------------------------------------
-- Multi-tenant scaffold
-- ----------------------------------------------------------------------------

CREATE TABLE organizations (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name       TEXT NOT NULL,
  slug       TEXT UNIQUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE organization_members (
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  user_id         UUID NOT NULL REFERENCES auth.users(id)    ON DELETE CASCADE,
  role            TEXT NOT NULL DEFAULT 'member'
                       CHECK (role IN ('owner','admin','member')),
  joined_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (organization_id, user_id)
);

-- ----------------------------------------------------------------------------
-- User profiles (extends auth.users)
-- ----------------------------------------------------------------------------

CREATE TABLE profiles (
  id         UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  name       TEXT,
  phone      TEXT,
  avatar_url TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- Elections
-- ----------------------------------------------------------------------------

CREATE TABLE elections (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id   UUID NOT NULL REFERENCES organizations(id),
  owner_id          UUID NOT NULL REFERENCES auth.users(id),
  title             TEXT NOT NULL,
  description       TEXT,
  start_at          TIMESTAMPTZ NOT NULL,
  end_at            TIMESTAMPTZ NOT NULL,
  status            TEXT NOT NULL DEFAULT 'draft'
                         CHECK (status IN ('draft','open','closed')),
  hide_live_results BOOLEAN NOT NULL DEFAULT true,
  closed_at         TIMESTAMPTZ,
  final_results     JSONB,
  total_votes       INT,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT election_window_valid CHECK (end_at > start_at)
);

CREATE INDEX idx_elections_org    ON elections(organization_id);
CREATE INDEX idx_elections_owner  ON elections(owner_id);
CREATE INDEX idx_elections_status ON elections(status);

-- Per-election HMAC secret. Never exposed via RLS. Used by cast_vote() to
-- compute voter_hmac in audit_logs so the audit trail can't be back-mapped
-- to voters even by someone with the eligibility list.
CREATE TABLE election_secrets (
  election_id UUID PRIMARY KEY REFERENCES elections(id) ON DELETE CASCADE,
  vote_secret BYTEA NOT NULL DEFAULT gen_random_bytes(32)
);

CREATE TABLE candidates (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  election_id   UUID NOT NULL REFERENCES elections(id) ON DELETE CASCADE,
  name          TEXT NOT NULL,
  description   TEXT,
  avatar_url    TEXT,
  vote_count    INT  NOT NULL DEFAULT 0,
  display_order INT  NOT NULL DEFAULT 0,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_candidates_election ON candidates(election_id);

-- Eligibility / invitations. invited_email is the stable key; voter_id is
-- populated by the auth.users INSERT trigger when the invited member signs up.
CREATE TABLE election_voters (
  election_id    UUID NOT NULL REFERENCES elections(id) ON DELETE CASCADE,
  invited_email  TEXT NOT NULL,
  voter_id       UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  invited_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (election_id, invited_email)
);

CREATE INDEX idx_election_voters_voter ON election_voters(voter_id)
  WHERE voter_id IS NOT NULL;
CREATE INDEX idx_election_voters_email ON election_voters(LOWER(invited_email));

-- Votes. The UNIQUE constraint is the physical guarantee of one-vote-per-voter.
-- receipt_token is what we return to the voter; the row PK never leaves the db.
CREATE TABLE votes (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  election_id   UUID NOT NULL REFERENCES elections(id),
  candidate_id  UUID NOT NULL REFERENCES candidates(id),
  voter_id      UUID NOT NULL REFERENCES auth.users(id),
  receipt_token UUID NOT NULL DEFAULT gen_random_uuid(),
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (election_id, voter_id),
  UNIQUE (receipt_token)
);

CREATE INDEX idx_votes_election ON votes(election_id);

CREATE TABLE audit_logs (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  election_id  UUID REFERENCES elections(id),
  action       TEXT NOT NULL,
  voter_hmac   TEXT,
  actor_id     UUID REFERENCES auth.users(id),
  metadata     JSONB,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_audit_election ON audit_logs(election_id);

-- ----------------------------------------------------------------------------
-- Triggers
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION create_election_secret()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO election_secrets (election_id) VALUES (NEW.id);
  RETURN NEW;
END;
$$;

CREATE TRIGGER on_election_created
  AFTER INSERT ON elections
  FOR EACH ROW EXECUTE FUNCTION create_election_secret();

-- When a new auth.users row appears, link any pending election_voters
-- invitations matching their email and create an empty profile row.
CREATE OR REPLACE FUNCTION link_invited_voter()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public AS $$
BEGIN
  UPDATE election_voters
     SET voter_id = NEW.id
   WHERE voter_id IS NULL
     AND LOWER(invited_email) = LOWER(NEW.email);

  INSERT INTO profiles (id) VALUES (NEW.id)
    ON CONFLICT (id) DO NOTHING;

  RETURN NEW;
END;
$$;

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION link_invited_voter();

-- ----------------------------------------------------------------------------
-- RPC: cast_vote — the single atomic call that replaces the Firestore flow
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION cast_vote(p_election_id UUID, p_candidate_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_voter_id UUID := auth.uid();
  v_status   TEXT;
  v_start    TIMESTAMPTZ;
  v_end      TIMESTAMPTZ;
  v_secret   BYTEA;
  v_receipt  UUID;
BEGIN
  IF v_voter_id IS NULL THEN
    RAISE EXCEPTION 'unauthenticated';
  END IF;

  SELECT status, start_at, end_at
    INTO v_status, v_start, v_end
    FROM elections
   WHERE id = p_election_id;

  IF v_status IS NULL              THEN RAISE EXCEPTION 'election_not_found'; END IF;
  IF v_status <> 'open'            THEN RAISE EXCEPTION 'election_not_open';  END IF;
  IF NOW() < v_start OR NOW() > v_end
                                   THEN RAISE EXCEPTION 'outside_window';     END IF;

  IF NOT EXISTS (
    SELECT 1 FROM election_voters
     WHERE election_id = p_election_id
       AND voter_id    = v_voter_id
  ) THEN
    RAISE EXCEPTION 'not_eligible';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM candidates
     WHERE id          = p_candidate_id
       AND election_id = p_election_id
  ) THEN
    RAISE EXCEPTION 'candidate_invalid';
  END IF;

  SELECT vote_secret INTO v_secret
    FROM election_secrets
   WHERE election_id = p_election_id;

  INSERT INTO votes (election_id, candidate_id, voter_id)
       VALUES (p_election_id, p_candidate_id, v_voter_id)
   RETURNING receipt_token INTO v_receipt;

  UPDATE candidates
     SET vote_count = vote_count + 1
   WHERE id          = p_candidate_id
     AND election_id = p_election_id;

  INSERT INTO audit_logs (election_id, action, voter_hmac, metadata)
       VALUES (
         p_election_id,
         'vote_cast',
         encode(hmac(v_voter_id::TEXT, v_secret, 'sha256'), 'hex'),
         jsonb_build_object('candidate_id', p_candidate_id)
       );

  RETURN jsonb_build_object(
    'success',       true,
    'receipt_token', v_receipt,
    'cast_at',       NOW()
  );

EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'already_voted';
END;
$$;

-- ----------------------------------------------------------------------------
-- RPC: open_election (draft -> open)
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION open_election(p_election_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE v_owner UUID; v_status TEXT;
BEGIN
  SELECT owner_id, status INTO v_owner, v_status
    FROM elections WHERE id = p_election_id;

  IF v_owner IS NULL          THEN RAISE EXCEPTION 'election_not_found'; END IF;
  IF v_owner <> auth.uid()    THEN RAISE EXCEPTION 'not_owner';          END IF;
  IF v_status <> 'draft'      THEN RAISE EXCEPTION 'invalid_status';     END IF;

  UPDATE elections SET status = 'open' WHERE id = p_election_id;

  INSERT INTO audit_logs (election_id, action, actor_id)
       VALUES (p_election_id, 'election_opened', auth.uid());

  RETURN jsonb_build_object('success', true);
END;
$$;

-- ----------------------------------------------------------------------------
-- RPC: close_election — snapshots final_results, freezes the outcome
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION close_election(p_election_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_owner   UUID;
  v_status  TEXT;
  v_results JSONB;
  v_total   INT;
BEGIN
  SELECT owner_id, status INTO v_owner, v_status
    FROM elections WHERE id = p_election_id;

  IF v_owner IS NULL                          THEN RAISE EXCEPTION 'election_not_found'; END IF;
  IF v_owner <> auth.uid()                    THEN RAISE EXCEPTION 'not_owner';          END IF;
  IF v_status NOT IN ('draft','open')         THEN RAISE EXCEPTION 'already_closed';     END IF;

  SELECT jsonb_object_agg(
           id::TEXT,
           jsonb_build_object('name', name, 'vote_count', vote_count)
         ),
         COALESCE(SUM(vote_count), 0)
    INTO v_results, v_total
    FROM candidates
   WHERE election_id = p_election_id;

  UPDATE elections
     SET status        = 'closed',
         closed_at     = NOW(),
         final_results = COALESCE(v_results, '{}'::jsonb),
         total_votes   = v_total
   WHERE id = p_election_id;

  INSERT INTO audit_logs (election_id, action, actor_id, metadata)
       VALUES (p_election_id, 'election_closed', auth.uid(),
               jsonb_build_object('total_votes', v_total));

  RETURN jsonb_build_object(
    'success',       true,
    'total_votes',   v_total,
    'final_results', COALESCE(v_results, '{}'::jsonb)
  );
END;
$$;

-- ----------------------------------------------------------------------------
-- Row Level Security
-- ----------------------------------------------------------------------------

ALTER TABLE organizations        ENABLE ROW LEVEL SECURITY;
ALTER TABLE organization_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE profiles             ENABLE ROW LEVEL SECURITY;
ALTER TABLE elections            ENABLE ROW LEVEL SECURITY;
ALTER TABLE election_secrets     ENABLE ROW LEVEL SECURITY;
ALTER TABLE candidates           ENABLE ROW LEVEL SECURITY;
ALTER TABLE election_voters      ENABLE ROW LEVEL SECURITY;
ALTER TABLE votes                ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_logs           ENABLE ROW LEVEL SECURITY;

-- organizations
CREATE POLICY org_read_for_members ON organizations
  FOR SELECT TO authenticated
  USING (
    id IN (SELECT organization_id FROM organization_members
            WHERE user_id = auth.uid())
  );

CREATE POLICY org_create_authenticated ON organizations
  FOR INSERT TO authenticated WITH CHECK (true);

-- organization_members
CREATE POLICY org_members_read ON organization_members
  FOR SELECT TO authenticated
  USING (
    user_id = auth.uid()
    OR organization_id IN (
      SELECT organization_id FROM organization_members WHERE user_id = auth.uid()
    )
  );

CREATE POLICY org_members_self_insert ON organization_members
  FOR INSERT TO authenticated
  WITH CHECK (user_id = auth.uid());

-- profiles
CREATE POLICY profiles_read_all ON profiles
  FOR SELECT TO authenticated USING (true);

CREATE POLICY profiles_insert_own ON profiles
  FOR INSERT TO authenticated WITH CHECK (id = auth.uid());

CREATE POLICY profiles_update_own ON profiles
  FOR UPDATE TO authenticated
  USING (id = auth.uid()) WITH CHECK (id = auth.uid());

-- elections
CREATE POLICY elections_owner_all ON elections
  FOR ALL TO authenticated
  USING (owner_id = auth.uid())
  WITH CHECK (owner_id = auth.uid());

CREATE POLICY elections_invited_read ON elections
  FOR SELECT TO authenticated
  USING (
    status <> 'draft'
    AND id IN (SELECT election_id FROM election_voters WHERE voter_id = auth.uid())
  );

-- election_secrets: no policies = no access for authenticated users.
-- Only SECURITY DEFINER functions running as the table owner can read it.

-- candidates
CREATE POLICY candidates_read ON candidates
  FOR SELECT TO authenticated
  USING (
    election_id IN (SELECT id FROM elections WHERE owner_id = auth.uid())
    OR election_id IN (SELECT election_id FROM election_voters WHERE voter_id = auth.uid())
  );

CREATE POLICY candidates_owner_write ON candidates
  FOR ALL TO authenticated
  USING (
    election_id IN (SELECT id FROM elections WHERE owner_id = auth.uid())
  )
  WITH CHECK (
    election_id IN (SELECT id FROM elections WHERE owner_id = auth.uid())
  );

-- election_voters
CREATE POLICY election_voters_owner ON election_voters
  FOR ALL TO authenticated
  USING (
    election_id IN (SELECT id FROM elections WHERE owner_id = auth.uid())
  )
  WITH CHECK (
    election_id IN (SELECT id FROM elections WHERE owner_id = auth.uid())
  );

CREATE POLICY election_voters_self_read ON election_voters
  FOR SELECT TO authenticated
  USING (voter_id = auth.uid());

-- votes: voter sees only their own row. No direct INSERT/UPDATE/DELETE policy
-- exists, so only cast_vote() (SECURITY DEFINER) can write.
CREATE POLICY votes_self_read ON votes
  FOR SELECT TO authenticated
  USING (voter_id = auth.uid());

-- audit_logs: owner can read logs for their elections
CREATE POLICY audit_logs_owner_read ON audit_logs
  FOR SELECT TO authenticated
  USING (
    election_id IN (SELECT id FROM elections WHERE owner_id = auth.uid())
  );

-- ----------------------------------------------------------------------------
-- Grants
-- ----------------------------------------------------------------------------

GRANT EXECUTE ON FUNCTION cast_vote(UUID, UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION open_election(UUID)   TO authenticated;
GRANT EXECUTE ON FUNCTION close_election(UUID)  TO authenticated;
