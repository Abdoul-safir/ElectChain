// Supabase Edge Function: send-reminder
//
// Sends a reminder email to every voter invited to an election who has not yet
// cast a ballot. Only the election owner may call it.
//
// Required env vars (set with `supabase secrets set ...` or in the dashboard):
//   - SUPABASE_URL              (auto-injected)
//   - SUPABASE_SERVICE_ROLE_KEY (auto-injected)
//   - RESEND_API_KEY            (https://resend.com — free tier: 100/day)
//   - REMINDER_FROM_EMAIL       e.g. "VotingSystem <noreply@yourdomain.com>"
//     (during testing you may use Resend's onboarding@resend.dev as From)
//
// Invoke from Flutter:
//   await Supabase.instance.client.functions.invoke(
//     'send-reminder',
//     body: {'election_id': electionId},
//   );

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

interface Payload {
  election_id?: string;
}

const RESEND_ENDPOINT = 'https://api.resend.com/emails';

Deno.serve(async (req) => {
  const cors = {
    'Access-Control-Allow-Origin':  '*',
    'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
    'Access-Control-Allow-Methods': 'POST, OPTIONS',
  };
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors });

  try {
    const authHeader = req.headers.get('Authorization');
    if (!authHeader) {
      return json({ error: 'missing_authorization' }, 401, cors);
    }

    const body: Payload = await req.json().catch(() => ({}));
    const electionId = body.election_id;
    if (!electionId) {
      return json({ error: 'missing_election_id' }, 400, cors);
    }

    const resendKey = Deno.env.get('RESEND_API_KEY');
    const fromAddr  = Deno.env.get('REMINDER_FROM_EMAIL');
    if (!resendKey || !fromAddr) {
      return json({ error: 'email_provider_not_configured' }, 500, cors);
    }

    const supabaseUrl     = Deno.env.get('SUPABASE_URL')!;
    const serviceRoleKey  = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;

    // 1) Verify the caller is signed in.
    const userClient = createClient(supabaseUrl, serviceRoleKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const { data: { user }, error: userErr } = await userClient.auth.getUser();
    if (userErr || !user) {
      return json({ error: 'unauthenticated' }, 401, cors);
    }

    // 2) Verify the caller owns the election (use service role to bypass RLS
    //    after the ownership check, so we can read all invited_voters rows).
    const adminClient = createClient(supabaseUrl, serviceRoleKey);

    const { data: election, error: electionErr } = await adminClient
      .from('elections')
      .select('id, owner_id, title, end_at')
      .eq('id', electionId)
      .maybeSingle();

    if (electionErr) return json({ error: electionErr.message }, 500, cors);
    if (!election)   return json({ error: 'election_not_found' }, 404, cors);
    if (election.owner_id !== user.id) {
      return json({ error: 'not_owner' }, 403, cors);
    }

    // 3) Find every invited voter who hasn't voted.
    const { data: pending, error: pendingErr } = await adminClient
      .from('election_voters')
      .select('invited_email')
      .eq('election_id', electionId)
      .is('voted_at', null);

    if (pendingErr) return json({ error: pendingErr.message }, 500, cors);

    if (!pending || pending.length === 0) {
      return json({ sent: 0, failed: 0, message: 'No pending voters.' }, 200, cors);
    }

    // 4) Send via Resend, one email per address. Batching could be added later.
    const subject = `Reminder: please vote in "${election.title}"`;
    const html    = renderEmail(election);
    const text    = renderEmailPlain(election);

    let sent = 0;
    let failed = 0;
    const errors: string[] = [];

    for (const row of pending) {
      const to = row.invited_email as string;
      try {
        const res = await fetch(RESEND_ENDPOINT, {
          method: 'POST',
          headers: {
            'Authorization': `Bearer ${resendKey}`,
            'Content-Type':  'application/json',
          },
          body: JSON.stringify({
            from:    fromAddr,
            to:      [to],
            subject,
            html,
            text,
          }),
        });
        if (res.ok) {
          sent++;
        } else {
          failed++;
          const errBody = await res.text();
          errors.push(`${to}: ${res.status} ${errBody.slice(0, 200)}`);
        }
      } catch (e) {
        failed++;
        errors.push(`${to}: ${String(e).slice(0, 200)}`);
      }
    }

    return json({ sent, failed, errors: errors.slice(0, 10) }, 200, cors);
  } catch (e) {
    return json({ error: String(e) }, 500, {
      'Access-Control-Allow-Origin': '*',
    });
  }
});

function json(body: unknown, status: number, extraHeaders: Record<string, string>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json', ...extraHeaders },
  });
}

function renderEmail(election: { title: string; end_at: string }): string {
  const closes = new Date(election.end_at).toLocaleString();
  return `
    <div style="font-family: -apple-system, sans-serif; max-width: 560px; margin: 0 auto;">
      <h2 style="color:#4f46e5">Reminder: your vote is still pending</h2>
      <p>You were invited to vote in <strong>${escapeHtml(election.title)}</strong>.</p>
      <p>Voting closes on <strong>${escapeHtml(closes)}</strong>. Please open the
        VotingSystem app and cast your ballot before then.</p>
      <p style="color:#6b7280; font-size: 12px; margin-top: 32px;">
        If you have already voted, please ignore this message — your ballot has
        been recorded.
      </p>
    </div>
  `;
}

function renderEmailPlain(election: { title: string; end_at: string }): string {
  const closes = new Date(election.end_at).toLocaleString();
  return [
    `Reminder: your vote is still pending`,
    ``,
    `You were invited to vote in "${election.title}".`,
    `Voting closes on ${closes}.`,
    ``,
    `Please open the VotingSystem app and cast your ballot before then.`,
    ``,
    `If you have already voted, please ignore this message.`,
  ].join('\n');
}

function escapeHtml(s: string): string {
  return s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
}
