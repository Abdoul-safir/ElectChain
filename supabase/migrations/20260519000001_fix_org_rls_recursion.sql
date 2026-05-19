-- ============================================================================
-- Break RLS recursion on organization_members + organizations.
-- The original org_members_read policy queries organization_members from its
-- own USING clause, which is self-recursive. organizations.org_read_for_members
-- queries organization_members too. Embedded selects (PostgREST) trip into
-- both paths and 500 with 42P17.
--
-- Replace both with predicates that route through SECURITY DEFINER helpers
-- (is_org_member), which bypass RLS internally.
-- ============================================================================

DROP POLICY IF EXISTS org_members_read     ON organization_members;
DROP POLICY IF EXISTS org_read_for_members ON organizations;

-- Each user can always read their own membership row.
CREATE POLICY org_members_self_read ON organization_members
  FOR SELECT TO authenticated
  USING (user_id = auth.uid());

-- Members of an org can read all membership rows in that org (so the member
-- roster page works for everyone). Uses the SECURITY DEFINER helper so we
-- don't re-enter the policy.
CREATE POLICY org_members_same_org_read ON organization_members
  FOR SELECT TO authenticated
  USING (public.is_org_member(organization_id));

-- Anyone who is a member of an org can read that org.
CREATE POLICY org_read_for_members ON organizations
  FOR SELECT TO authenticated
  USING (public.is_org_member(id));
