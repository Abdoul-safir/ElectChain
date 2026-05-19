import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/candidate_model.dart';
import '../models/election_model.dart';

/// All election-domain Supabase calls: elections, candidates, voters, voting.
/// Kept as one repository because they form a single bounded context and are
/// always touched together. Split later if any one outgrows the others.
class ElectionsRepository {
  ElectionsRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String? get _uid => _client.auth.currentUser?.id;

  // ---------------- Organizations ----------------

  Future<String?> ensureDefaultOrganization({String fallbackLabel = 'My workspace'}) async {
    final uid = _uid;
    if (uid == null) return null;

    final existing = await _client
        .from('organization_members')
        .select('organization_id')
        .eq('user_id', uid)
        .limit(1)
        .maybeSingle();
    if (existing != null) return existing['organization_id'] as String;

    final org = await _client
        .from('organizations')
        .insert({'name': fallbackLabel})
        .select()
        .single();

    await _client.from('organization_members').insert({
      'organization_id': org['id'],
      'user_id':         uid,
      'role':            'owner',
    });

    return org['id'] as String;
  }

  // ---------------- Elections ----------------

  Future<ElectionModel> createDraftElection({
    required String   organizationId,
    required String   ownerId,
    required String   title,
    String?           description,
    required DateTime startAt,
    required DateTime endAt,
    bool              hideLiveResults = true,
  }) async {
    final row = await _client.from('elections').insert({
      'organization_id':   organizationId,
      'owner_id':          ownerId,
      'title':             title,
      'description':       description,
      'start_at':          startAt.toUtc().toIso8601String(),
      'end_at':            endAt  .toUtc().toIso8601String(),
      'hide_live_results': hideLiveResults,
    }).select().single();
    return ElectionModel.fromJson(row);
  }

  Future<List<ElectionModel>> listOwnedElections() async {
    final uid = _uid;
    if (uid == null) return const [];
    final rows = await _client
        .from('elections')
        .select()
        .eq('owner_id', uid)
        .order('created_at', ascending: false);
    return (rows as List)
        .map((r) => ElectionModel.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  Future<List<ElectionModel>> listInvitedElections() async {
    // RLS restricts to non-draft elections the caller has been invited to.
    final rows = await _client
        .from('elections')
        .select()
        .neq('status', 'draft')
        .order('start_at', ascending: false);
    return (rows as List)
        .map((r) => ElectionModel.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  Stream<ElectionModel?> watchElection(String electionId) {
    return _client
        .from('elections')
        .stream(primaryKey: ['id'])
        .eq('id', electionId)
        .map((rows) => rows.isEmpty ? null : ElectionModel.fromJson(rows.first));
  }

  Future<void> openElection(String electionId) async {
    await _client.rpc('open_election', params: {'p_election_id': electionId});
  }

  Future<Map<String, dynamic>> closeElection(String electionId) async {
    final res = await _client
        .rpc('close_election', params: {'p_election_id': electionId});
    return Map<String, dynamic>.from(res as Map);
  }

  // ---------------- Candidates ----------------

  Future<CandidateModel> addCandidate({
    required String electionId,
    required String name,
    String?         description,
    String?         avatarUrl,
  }) async {
    final row = await _client.from('candidates').insert({
      'election_id': electionId,
      'name':        name,
      'description': description,
      'avatar_url':  avatarUrl,
    }).select().single();
    return CandidateModel.fromJson(row);
  }

  Stream<List<CandidateModel>> watchCandidates(String electionId) {
    return _client
        .from('candidates')
        .stream(primaryKey: ['id'])
        .eq('election_id', electionId)
        .order('display_order')
        .map((rows) => rows.map(CandidateModel.fromJson).toList());
  }

  Future<List<CandidateModel>> listCandidates(String electionId) async {
    final rows = await _client
        .from('candidates')
        .select()
        .eq('election_id', electionId)
        .order('display_order');
    return (rows as List)
        .map((r) => CandidateModel.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  // ---------------- Voters / invitations ----------------

  Future<int> inviteVoters({
    required String       electionId,
    required List<String> emails,
  }) async {
    final cleaned = emails
        .map((e) => e.trim().toLowerCase())
        .where((e) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e))
        .toSet()
        .toList();
    if (cleaned.isEmpty) return 0;

    final rows = cleaned
        .map((email) => {'election_id': electionId, 'invited_email': email})
        .toList();
    await _client.from('election_voters').upsert(
      rows,
      onConflict: 'election_id,invited_email',
      ignoreDuplicates: true,
    );
    return cleaned.length;
  }

  Future<List<Map<String, dynamic>>> listInvitedVoters(String electionId) async {
    final rows = await _client
        .from('election_voters')
        .select('invited_email, voter_id, invited_at, voted_at')
        .eq('election_id', electionId)
        .order('invited_at');
    return (rows as List).cast<Map<String, dynamic>>();
  }

  Future<void> removeInvitation({
    required String electionId,
    required String email,
  }) async {
    await _client
        .from('election_voters')
        .delete()
        .eq('election_id', electionId)
        .eq('invited_email', email.toLowerCase());
  }

  Future<int> countInvitedVoters(String electionId) async {
    final rows = await _client
        .from('election_voters')
        .select('election_id')
        .eq('election_id', electionId);
    return (rows as List).length;
  }

  Future<int> countVotes(String electionId) async {
    final rows = await _client
        .from('votes')
        .select('id')
        .eq('election_id', electionId);
    return (rows as List).length;
  }

  // ---------------- Voting ----------------

  Future<Map<String, dynamic>> castVote({
    required String electionId,
    required String candidateId,
  }) async {
    final res = await _client.rpc('cast_vote', params: {
      'p_election_id':  electionId,
      'p_candidate_id': candidateId,
    });
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Set<String>> loadMyVotedElectionIds() async {
    final uid = _uid;
    if (uid == null) return const {};
    final rows = await _client
        .from('votes')
        .select('election_id')
        .eq('voter_id', uid);
    return (rows as List)
        .map((r) => r['election_id'] as String)
        .toSet();
  }

  // ---------------- Edge Functions ----------------

  Future<Map<String, dynamic>> sendReminders(String electionId) async {
    final res = await _client.functions.invoke(
      'send-reminder',
      body: {'election_id': electionId},
    );
    return res.data is Map
        ? Map<String, dynamic>.from(res.data as Map)
        : const {};
  }
}
