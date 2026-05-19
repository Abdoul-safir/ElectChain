-- cast_vote was calling hmac(text, bytea, 'sha256'), which matches no
-- pgcrypto overload — only hmac(text,text,text) and hmac(bytea,bytea,text)
-- exist. Convert v_voter_id to bytea so both data and key are bytea.

CREATE OR REPLACE FUNCTION cast_vote(p_election_id UUID, p_candidate_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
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

  UPDATE election_voters
     SET voted_at = NOW()
   WHERE election_id = p_election_id
     AND voter_id    = v_voter_id;

  INSERT INTO audit_logs (election_id, action, voter_hmac, metadata)
       VALUES (
         p_election_id,
         'vote_cast',
         encode(
           hmac(convert_to(v_voter_id::TEXT, 'UTF8'), v_secret, 'sha256'),
           'hex'
         ),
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
