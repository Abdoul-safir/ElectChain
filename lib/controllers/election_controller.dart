import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/election_model.dart';
import '../models/candidate_model.dart';
import 'user_controller.dart';

class ElectionController extends GetxController {
  final SupabaseClient _supabase = Supabase.instance.client;

  final RxList<ElectionModel> myElections      = <ElectionModel>[].obs;
  final RxList<ElectionModel> invitedElections = <ElectionModel>[].obs;
  final RxSet<String>         votedElectionIds = <String>{}.obs;
  final Rxn<ElectionModel>    current          = Rxn<ElectionModel>();

  bool hasVoted(String electionId) => votedElectionIds.contains(electionId);

  String? get _uid => _supabase.auth.currentUser?.id;

  // --------------------------------------------------------------------------
  // Organizations — pilot is single-tenant; each user gets a default workspace.
  // --------------------------------------------------------------------------

  Future<String?> ensureDefaultOrganization() async {
    final uid = _uid;
    if (uid == null) return null;

    final existing = await _supabase
        .from('organization_members')
        .select('organization_id')
        .eq('user_id', uid)
        .limit(1)
        .maybeSingle();

    if (existing != null) return existing['organization_id'] as String;

    final profile = Get.find<UserController>().user;
    final label   = (profile.name?.isNotEmpty ?? false)
        ? '${profile.name}\'s workspace'
        : '${profile.email ?? 'My'} workspace';

    final org = await _supabase
        .from('organizations')
        .insert({'name': label})
        .select()
        .single();

    await _supabase.from('organization_members').insert({
      'organization_id': org['id'],
      'user_id':         uid,
      'role':            'owner',
    });

    return org['id'] as String;
  }

  // --------------------------------------------------------------------------
  // Elections
  // --------------------------------------------------------------------------

  Future<ElectionModel?> createDraft({
    required String   title,
    String?           description,
    required DateTime startAt,
    required DateTime endAt,
    bool              hideLiveResults = true,
    String?           organizationId,
  }) async {
    final uid = _uid;
    if (uid == null) {
      Get.snackbar('Not signed in', 'Please sign in first.');
      return null;
    }

    final orgId = organizationId ?? await ensureDefaultOrganization();
    if (orgId == null) return null;

    if (!endAt.isAfter(startAt)) {
      Get.snackbar('Invalid dates', 'End must be after start.');
      return null;
    }

    try {
      final row = await _supabase.from('elections').insert({
        'organization_id':   orgId,
        'owner_id':          uid,
        'title':             title,
        'description':       description,
        'start_at':          startAt.toUtc().toIso8601String(),
        'end_at':            endAt  .toUtc().toIso8601String(),
        'hide_live_results': hideLiveResults,
      }).select().single();

      final election = ElectionModel.fromJson(row);
      current.value = election;
      await loadMyElections();
      return election;
    } on PostgrestException catch (e) {
      Get.snackbar('Could not create election', e.message);
      return null;
    }
  }

  Future<void> loadMyElections() async {
    final uid = _uid;
    if (uid == null) return;
    final rows = await _supabase
        .from('elections')
        .select()
        .eq('owner_id', uid)
        .order('created_at', ascending: false);
    myElections.assignAll(
      (rows as List).map((r) => ElectionModel.fromJson(r as Map<String, dynamic>)),
    );
  }

  Future<void> loadInvitedElections() async {
    final uid = _uid;
    if (uid == null) return;
    // RLS (elections_invited_read) already restricts to elections this user
    // has been invited to and where status != 'draft'.
    final rows = await _supabase
        .from('elections')
        .select()
        .neq('status', 'draft')
        .order('start_at', ascending: false);
    invitedElections.assignAll(
      (rows as List).map((r) => ElectionModel.fromJson(r as Map<String, dynamic>)),
    );
  }

  Future<void> loadMyVoteRecord() async {
    final uid = _uid;
    if (uid == null) return;
    final rows = await _supabase
        .from('votes')
        .select('election_id')
        .eq('voter_id', uid);
    votedElectionIds.assignAll(
      (rows as List).map((r) => r['election_id'] as String),
    );
  }

  Future<void> refreshAll() async {
    await Future.wait([
      loadMyElections(),
      loadInvitedElections(),
      loadMyVoteRecord(),
    ]);
  }

  Stream<ElectionModel?> watchElection(String electionId) {
    return _supabase
        .from('elections')
        .stream(primaryKey: ['id'])
        .eq('id', electionId)
        .map((rows) => rows.isEmpty
            ? null
            : ElectionModel.fromJson(rows.first));
  }

  Future<bool> openElection(String electionId) async {
    try {
      await _supabase.rpc('open_election', params: {'p_election_id': electionId});
      await loadMyElections();
      return true;
    } on PostgrestException catch (e) {
      Get.snackbar('Could not open election', _humanizeError(e.message));
      return false;
    }
  }

  Future<Map<String, dynamic>?> closeElection(String electionId) async {
    try {
      final res = await _supabase
          .rpc('close_election', params: {'p_election_id': electionId});
      await loadMyElections();
      return Map<String, dynamic>.from(res as Map);
    } on PostgrestException catch (e) {
      Get.snackbar('Could not close election', _humanizeError(e.message));
      return null;
    }
  }

  // --------------------------------------------------------------------------
  // Candidates
  // --------------------------------------------------------------------------

  Future<CandidateModel?> addCandidate({
    required String electionId,
    required String name,
    String?         description,
    String?         avatarUrl,
  }) async {
    try {
      final row = await _supabase.from('candidates').insert({
        'election_id': electionId,
        'name':        name,
        'description': description,
        'avatar_url':  avatarUrl,
      }).select().single();
      return CandidateModel.fromJson(row);
    } on PostgrestException catch (e) {
      Get.snackbar('Could not add candidate', e.message);
      return null;
    }
  }

  Stream<List<CandidateModel>> watchCandidates(String electionId) {
    return _supabase
        .from('candidates')
        .stream(primaryKey: ['id'])
        .eq('election_id', electionId)
        .order('display_order')
        .map((rows) => rows
            .map((r) => CandidateModel.fromJson(r))
            .toList());
  }

  Future<List<CandidateModel>> listCandidates(String electionId) async {
    final rows = await _supabase
        .from('candidates')
        .select()
        .eq('election_id', electionId)
        .order('display_order');
    return (rows as List)
        .map((r) => CandidateModel.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  // --------------------------------------------------------------------------
  // Voter invitations
  // --------------------------------------------------------------------------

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

    try {
      await _supabase.from('election_voters').upsert(
        rows,
        onConflict: 'election_id,invited_email',
        ignoreDuplicates: true,
      );
      return cleaned.length;
    } on PostgrestException catch (e) {
      Get.snackbar('Could not import voter list', e.message);
      return 0;
    }
  }

  Future<List<Map<String, dynamic>>> listInvitedVoters(String electionId) async {
    final rows = await _supabase
        .from('election_voters')
        .select('invited_email, voter_id, invited_at, voted_at')
        .eq('election_id', electionId)
        .order('invited_at');
    return (rows as List).cast<Map<String, dynamic>>();
  }

  Future<bool> removeInvitation({
    required String electionId,
    required String email,
  }) async {
    try {
      await _supabase
          .from('election_voters')
          .delete()
          .eq('election_id', electionId)
          .eq('invited_email', email.toLowerCase());
      return true;
    } on PostgrestException catch (e) {
      Get.snackbar('Could not remove invitation', e.message);
      return false;
    }
  }

  Future<int> countInvitedVoters(String electionId) async {
    final rows = await _supabase
        .from('election_voters')
        .select('election_id')
        .eq('election_id', electionId);
    return (rows as List).length;
  }

  Future<int> countVotes(String electionId) async {
    final rows = await _supabase
        .from('votes')
        .select('id')
        .eq('election_id', electionId);
    return (rows as List).length;
  }

  // --------------------------------------------------------------------------
  // Helpers
  // --------------------------------------------------------------------------

  String _humanizeError(String code) {
    switch (code) {
      case 'not_owner':         return 'Only the election owner can do that.';
      case 'invalid_status':    return 'Election is not in a state that allows this action.';
      case 'already_closed':    return 'This election is already closed.';
      case 'election_not_found':return 'Election could not be found.';
      default:                  return code;
    }
  }
}
