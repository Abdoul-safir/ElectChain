-- Seed data for local development. Loaded by `supabase db reset`.
--
-- Creates 4 test accounts (1 admin + 3 voters), one organization, and one
-- open election with two candidates. Voter invites are pre-linked to the
-- voter user IDs so cast_vote() works without any additional setup.
--
-- Test credentials (password is the same for all):
--   admin@test.local   / password123   (election owner)
--   voter1@test.local  / password123   (Alice)
--   voter2@test.local  / password123   (Bob)
--   voter3@test.local  / password123   (Charlie)

DO $$
DECLARE
  v_admin_id    uuid := '11111111-1111-1111-1111-111111111111';
  v_voter1_id   uuid := '22222222-2222-2222-2222-222222222222';
  v_voter2_id   uuid := '33333333-3333-3333-3333-333333333333';
  v_voter3_id   uuid := '44444444-4444-4444-4444-444444444444';
  v_org_id      uuid := '55555555-5555-5555-5555-555555555555';
  v_election_id uuid := '66666666-6666-6666-6666-666666666666';
  v_cand_a_id   uuid := '77777777-7777-7777-7777-777777777777';
  v_cand_b_id   uuid := '88888888-8888-8888-8888-888888888888';

  v_users CONSTANT jsonb := jsonb_build_array(
    jsonb_build_object('id', v_admin_id,  'email', 'admin@test.local',  'name', 'Test Admin'),
    jsonb_build_object('id', v_voter1_id, 'email', 'voter1@test.local', 'name', 'Alice Voter'),
    jsonb_build_object('id', v_voter2_id, 'email', 'voter2@test.local', 'name', 'Bob Voter'),
    jsonb_build_object('id', v_voter3_id, 'email', 'voter3@test.local', 'name', 'Charlie Voter')
  );
  v_user jsonb;
BEGIN

-- ---------------- Auth users ----------------
FOR v_user IN SELECT * FROM jsonb_array_elements(v_users) LOOP
  INSERT INTO auth.users (
    instance_id, id, aud, role, email, encrypted_password,
    email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
    created_at, updated_at,
    confirmation_token, recovery_token,
    email_change, email_change_token_new
  ) VALUES (
    '00000000-0000-0000-0000-000000000000',
    (v_user->>'id')::uuid,
    'authenticated', 'authenticated',
    v_user->>'email',
    crypt('password123', gen_salt('bf')),
    NOW(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    jsonb_build_object('name', v_user->>'name'),
    NOW(), NOW(),
    '', '', '', ''
  )
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO auth.identities (
    id, user_id, provider_id, provider, identity_data,
    last_sign_in_at, created_at, updated_at
  ) VALUES (
    gen_random_uuid(),
    (v_user->>'id')::uuid,
    v_user->>'id',
    'email',
    jsonb_build_object('sub', v_user->>'id', 'email', v_user->>'email'),
    NOW(), NOW(), NOW()
  )
  ON CONFLICT (provider, provider_id) DO NOTHING;
END LOOP;

-- The on_auth_user_created trigger creates empty profile rows. Fill in names.
UPDATE profiles SET name = 'Test Admin'    WHERE id = v_admin_id;
UPDATE profiles SET name = 'Alice Voter'   WHERE id = v_voter1_id;
UPDATE profiles SET name = 'Bob Voter'     WHERE id = v_voter2_id;
UPDATE profiles SET name = 'Charlie Voter' WHERE id = v_voter3_id;

-- ---------------- Organization ----------------
INSERT INTO organizations (id, name, slug)
VALUES (v_org_id, 'Test Org', 'test-org')
ON CONFLICT (id) DO NOTHING;

INSERT INTO organization_members (organization_id, user_id, role) VALUES
  (v_org_id, v_admin_id,  'owner'),
  (v_org_id, v_voter1_id, 'member'),
  (v_org_id, v_voter2_id, 'member'),
  (v_org_id, v_voter3_id, 'member')
ON CONFLICT (organization_id, user_id) DO NOTHING;

-- ---------------- Election ----------------
-- Status = 'open' and within the time window so cast_vote() succeeds immediately.
INSERT INTO elections (
  id, organization_id, owner_id, title, description,
  start_at, end_at, status, hide_live_results
) VALUES (
  v_election_id, v_org_id, v_admin_id,
  'Test Election',
  'Local dev fixture. Pick A or B.',
  NOW() - interval '1 hour',
  NOW() + interval '7 days',
  'open',
  true
)
ON CONFLICT (id) DO NOTHING;

-- ---------------- Candidates ----------------
INSERT INTO candidates (id, election_id, name, description, display_order) VALUES
  (v_cand_a_id, v_election_id, 'Option A', 'The first option', 0),
  (v_cand_b_id, v_election_id, 'Option B', 'The second option', 1)
ON CONFLICT (id) DO NOTHING;

-- ---------------- Voter eligibility ----------------
INSERT INTO election_voters (election_id, invited_email, voter_id) VALUES
  (v_election_id, 'voter1@test.local', v_voter1_id),
  (v_election_id, 'voter2@test.local', v_voter2_id),
  (v_election_id, 'voter3@test.local', v_voter3_id)
ON CONFLICT (election_id, invited_email) DO UPDATE
  SET voter_id = EXCLUDED.voter_id;

END $$;

-- ============================================================================
-- DEMO DATA — Two more organizations, three more elections in different states,
-- some completed votes, and a couple of pending invitations.
-- Lets the UI showcase admin vs member views, closed-results dashboards,
-- and the pending-invitation panel.
-- ============================================================================

DO $$
DECLARE
  v_admin_id      uuid := '11111111-1111-1111-1111-111111111111';
  v_voter1_id     uuid := '22222222-2222-2222-2222-222222222222';
  v_voter2_id     uuid := '33333333-3333-3333-3333-333333333333';
  v_voter3_id     uuid := '44444444-4444-4444-4444-444444444444';
  v_test_org      uuid := '55555555-5555-5555-5555-555555555555';

  v_riverside_id  uuid := '60000001-0000-0000-0000-000000000001';
  v_acme_id       uuid := '60000002-0000-0000-0000-000000000002';

  v_snack_id      uuid := '70000001-0000-0000-0000-000000000001';  -- closed
  v_chair_id      uuid := '70000002-0000-0000-0000-000000000002';  -- draft
  v_gate_id       uuid := '70000003-0000-0000-0000-000000000003';  -- open + votes
  v_focus_id      uuid := '70000004-0000-0000-0000-000000000004';  -- open

  v_snack_a       uuid := '80000001-0000-0000-0000-000000000001';
  v_snack_b       uuid := '80000002-0000-0000-0000-000000000002';
  v_snack_c       uuid := '80000003-0000-0000-0000-000000000003';
  v_chair_a       uuid := '80000004-0000-0000-0000-000000000004';
  v_chair_b       uuid := '80000005-0000-0000-0000-000000000005';
  v_gate_navy     uuid := '80000006-0000-0000-0000-000000000006';
  v_gate_green    uuid := '80000007-0000-0000-0000-000000000007';
  v_gate_red      uuid := '80000008-0000-0000-0000-000000000008';
  v_focus_a       uuid := '80000009-0000-0000-0000-000000000009';
  v_focus_b       uuid := '80000010-0000-0000-0000-000000000010';
BEGIN

-- ---------------- Organizations ----------------
INSERT INTO organizations (id, name, slug) VALUES
  (v_riverside_id, 'Riverside HOA',   'riverside-hoa'),
  (v_acme_id,      'Acme Inc Board',  'acme-inc-board')
ON CONFLICT (id) DO NOTHING;

-- Riverside HOA: admin owner, voter1 admin, voter2/3 members
INSERT INTO organization_members (organization_id, user_id, role) VALUES
  (v_riverside_id, v_admin_id,  'owner'),
  (v_riverside_id, v_voter1_id, 'admin'),
  (v_riverside_id, v_voter2_id, 'member'),
  (v_riverside_id, v_voter3_id, 'member')
ON CONFLICT (organization_id, user_id) DO NOTHING;

-- Acme: voter1 owner (so admin@ sees the "member" lens here), admin member,
-- voter2 admin. voter3 is intentionally NOT a member — they shouldn't see
-- anything from Acme.
INSERT INTO organization_members (organization_id, user_id, role) VALUES
  (v_acme_id, v_voter1_id, 'owner'),
  (v_acme_id, v_admin_id,  'member'),
  (v_acme_id, v_voter2_id, 'admin')
ON CONFLICT (organization_id, user_id) DO NOTHING;

-- ---------------- Pending invitations ----------------
INSERT INTO organization_invitations (organization_id, invited_email, invited_by, role) VALUES
  (v_riverside_id, 'alice.new@example.com',      v_admin_id,  'member'),
  (v_riverside_id, 'external@partner.com',       v_admin_id,  'admin'),
  (v_acme_id,      'q3-consultant@example.com',  v_voter1_id, 'admin')
ON CONFLICT (organization_id, invited_email) DO NOTHING;

-- ---------------- Test Org: "Best office snack" (CLOSED with results) ----
INSERT INTO elections (
  id, organization_id, owner_id, title, description,
  start_at, end_at, status, hide_live_results, closed_at,
  final_results, total_votes
) VALUES (
  v_snack_id, v_test_org, v_admin_id,
  'Best office snack',
  'A friendly poll to decide what we keep in the kitchen.',
  NOW() - interval '20 days',
  NOW() - interval '14 days',
  'closed', true, NOW() - interval '14 days',
  jsonb_build_object(
    v_snack_a::text, jsonb_build_object('name', 'Granola bars', 'vote_count', 2),
    v_snack_b::text, jsonb_build_object('name', 'Mixed nuts',   'vote_count', 1),
    v_snack_c::text, jsonb_build_object('name', 'Apples',       'vote_count', 1)
  ),
  4
) ON CONFLICT (id) DO NOTHING;

INSERT INTO candidates (id, election_id, name, description, display_order, vote_count) VALUES
  (v_snack_a, v_snack_id, 'Granola bars', 'Sweet, portable, slightly oat-y.',  0, 2),
  (v_snack_b, v_snack_id, 'Mixed nuts',   'Protein-rich, occasionally salty.', 1, 1),
  (v_snack_c, v_snack_id, 'Apples',       'Fresh and cheap. Bring a knife.',   2, 1)
ON CONFLICT (id) DO NOTHING;

INSERT INTO election_voters (election_id, invited_email, voter_id, voted_at) VALUES
  (v_snack_id, 'admin@test.local',  v_admin_id,  NOW() - interval '15 days'),
  (v_snack_id, 'voter1@test.local', v_voter1_id, NOW() - interval '15 days'),
  (v_snack_id, 'voter2@test.local', v_voter2_id, NOW() - interval '16 days'),
  (v_snack_id, 'voter3@test.local', v_voter3_id, NOW() - interval '14 days 6 hours')
ON CONFLICT (election_id, invited_email) DO UPDATE
  SET voter_id = EXCLUDED.voter_id, voted_at = EXCLUDED.voted_at;

INSERT INTO votes (election_id, candidate_id, voter_id, created_at) VALUES
  (v_snack_id, v_snack_a, v_admin_id,  NOW() - interval '15 days'),
  (v_snack_id, v_snack_a, v_voter1_id, NOW() - interval '15 days'),
  (v_snack_id, v_snack_b, v_voter2_id, NOW() - interval '16 days'),
  (v_snack_id, v_snack_c, v_voter3_id, NOW() - interval '14 days 6 hours')
ON CONFLICT (election_id, voter_id) DO NOTHING;

-- ---------------- Test Org: "Q3 board chair" (DRAFT) ----
INSERT INTO elections (
  id, organization_id, owner_id, title, description,
  start_at, end_at, status, hide_live_results
) VALUES (
  v_chair_id, v_test_org, v_admin_id,
  'Q3 board chair',
  'Pick who will chair the board for Q3 2026.',
  NOW() + interval '7 days', NOW() + interval '14 days',
  'draft', true
) ON CONFLICT (id) DO NOTHING;

INSERT INTO candidates (id, election_id, name, description, display_order, vote_count) VALUES
  (v_chair_a, v_chair_id, 'Priya Mahadevan', 'Five years on the board. Champion of the audit reforms.', 0, 0),
  (v_chair_b, v_chair_id, 'Marc Beaufort',   'Newcomer. Background in public-sector finance.',          1, 0)
ON CONFLICT (id) DO NOTHING;

-- ---------------- Riverside HOA: "New gate color" (OPEN, partial votes) ----
-- hide_live_results = false so the live bar chart renders for voters too.
INSERT INTO elections (
  id, organization_id, owner_id, title, description,
  start_at, end_at, status, hide_live_results
) VALUES (
  v_gate_id, v_riverside_id, v_admin_id,
  'New gate color',
  'The committee narrowed it down to three. Pick your favorite.',
  NOW() - interval '2 days', NOW() + interval '5 days',
  'open', false
) ON CONFLICT (id) DO NOTHING;

INSERT INTO candidates (id, election_id, name, description, display_order, vote_count) VALUES
  (v_gate_navy,  v_gate_id, 'Slate navy',   'Calming, matches the trim.',  0, 1),
  (v_gate_green, v_gate_id, 'Forest green', 'Bold, very community.',       1, 1),
  (v_gate_red,   v_gate_id, 'Rusted red',   'Striking, hides graffiti.',   2, 0)
ON CONFLICT (id) DO NOTHING;

INSERT INTO election_voters (election_id, invited_email, voter_id, voted_at) VALUES
  (v_gate_id, 'admin@test.local',  v_admin_id,  NULL),
  (v_gate_id, 'voter1@test.local', v_voter1_id, NOW() - interval '1 day'),
  (v_gate_id, 'voter2@test.local', v_voter2_id, NOW() - interval '5 hours'),
  (v_gate_id, 'voter3@test.local', v_voter3_id, NULL)
ON CONFLICT (election_id, invited_email) DO UPDATE
  SET voter_id = EXCLUDED.voter_id, voted_at = EXCLUDED.voted_at;

INSERT INTO votes (election_id, candidate_id, voter_id, created_at) VALUES
  (v_gate_id, v_gate_navy,  v_voter1_id, NOW() - interval '1 day'),
  (v_gate_id, v_gate_green, v_voter2_id, NOW() - interval '5 hours')
ON CONFLICT (election_id, voter_id) DO NOTHING;

-- ---------------- Acme Inc Board: "Next quarter focus" (OPEN, no votes) ----
INSERT INTO elections (
  id, organization_id, owner_id, title, description,
  start_at, end_at, status, hide_live_results
) VALUES (
  v_focus_id, v_acme_id, v_voter1_id,
  'Next quarter focus',
  'Where should the board allocate the most attention next quarter?',
  NOW() - interval '1 hour', NOW() + interval '10 days',
  'open', true
) ON CONFLICT (id) DO NOTHING;

INSERT INTO candidates (id, election_id, name, description, display_order, vote_count) VALUES
  (v_focus_a, v_focus_id, 'Customer success', 'Reduce churn, raise NPS.',     0, 0),
  (v_focus_b, v_focus_id, 'Product velocity', 'Ship the migration backlog.',  1, 0)
ON CONFLICT (id) DO NOTHING;

INSERT INTO election_voters (election_id, invited_email, voter_id) VALUES
  (v_focus_id, 'admin@test.local',  v_admin_id),
  (v_focus_id, 'voter1@test.local', v_voter1_id),
  (v_focus_id, 'voter2@test.local', v_voter2_id)
ON CONFLICT (election_id, invited_email) DO UPDATE
  SET voter_id = EXCLUDED.voter_id;

END $$;
