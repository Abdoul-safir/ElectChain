-- ============================================================================
-- Break mutual RLS recursion between elections, election_voters, and candidates
-- by replacing cross-table sub-SELECTs in policies with SECURITY DEFINER
-- helper functions. The helpers bypass RLS internally so policy evaluation
-- on one table no longer triggers policy evaluation on another.
-- ============================================================================

CREATE OR REPLACE FUNCTION public.is_election_owner(p_election_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM elections
     WHERE id = p_election_id
       AND owner_id = auth.uid()
  );
$$;

CREATE OR REPLACE FUNCTION public.is_election_voter(p_election_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM election_voters
     WHERE election_id = p_election_id
       AND voter_id = auth.uid()
  );
$$;

GRANT EXECUTE ON FUNCTION public.is_election_owner(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_election_voter(UUID) TO authenticated;

-- ---- elections ----
DROP POLICY IF EXISTS elections_invited_read ON elections;
CREATE POLICY elections_invited_read ON elections
  FOR SELECT TO authenticated
  USING (
    status <> 'draft'
    AND public.is_election_voter(id)
  );

-- ---- election_voters ----
DROP POLICY IF EXISTS election_voters_owner ON election_voters;
CREATE POLICY election_voters_owner ON election_voters
  FOR ALL TO authenticated
  USING      (public.is_election_owner(election_id))
  WITH CHECK (public.is_election_owner(election_id));

-- ---- candidates ----
DROP POLICY IF EXISTS candidates_read ON candidates;
CREATE POLICY candidates_read ON candidates
  FOR SELECT TO authenticated
  USING (
    public.is_election_owner(election_id)
    OR public.is_election_voter(election_id)
  );

DROP POLICY IF EXISTS candidates_owner_write ON candidates;
CREATE POLICY candidates_owner_write ON candidates
  FOR ALL TO authenticated
  USING      (public.is_election_owner(election_id))
  WITH CHECK (public.is_election_owner(election_id));

-- ---- audit_logs ----
DROP POLICY IF EXISTS audit_logs_owner_read ON audit_logs;
CREATE POLICY audit_logs_owner_read ON audit_logs
  FOR SELECT TO authenticated
  USING (public.is_election_owner(election_id));
