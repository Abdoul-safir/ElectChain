import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/candidate_model.dart';
import '../../models/election_model.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/elections_repository.dart';
import 'election_state.dart';

class ElectionCubit extends Cubit<ElectionState> {
  ElectionCubit({
    required ElectionsRepository elections,
    required AuthRepository auth,
  })  : _elections = elections,
        _auth = auth,
        super(ElectionState.initial);

  final ElectionsRepository _elections;
  final AuthRepository _auth;

  void reset() => emit(ElectionState.initial);

  Stream<ElectionModel?> watchElection(String electionId) =>
      _elections.watchElection(electionId);

  Stream<List<CandidateModel>> watchCandidates(String electionId) =>
      _elections.watchCandidates(electionId);

  Future<void> refreshAll() async {
    emit(state.copyWith(loading: true));
    try {
      final results = await Future.wait([
        _elections.listOwnedElections(),
        _elections.listInvitedElections(),
        _elections.loadMyVotedElectionIds(),
      ]);
      emit(state.copyWith(
        myElections:      results[0] as List<ElectionModel>,
        invitedElections: results[1] as List<ElectionModel>,
        votedElectionIds: results[2] as Set<String>,
        loading:          false,
      ));
    } catch (_) {
      emit(state.copyWith(loading: false));
    }
  }

  Future<String?> ensureDefaultOrganization() async {
    final profile = await _auth.loadProfile();
    final label = (profile.name?.isNotEmpty ?? false)
        ? '${profile.name}\'s workspace'
        : '${profile.email ?? 'My'} workspace';
    return _elections.ensureDefaultOrganization(fallbackLabel: label);
  }

  Future<ElectionModel?> createDraft({
    required String title,
    String? description,
    required DateTime startAt,
    required DateTime endAt,
    bool hideLiveResults = true,
    String? organizationId,
  }) async {
    final uid = _auth.currentUser?.id;
    if (uid == null) return null;

    final orgId = organizationId ?? await ensureDefaultOrganization();
    if (orgId == null) return null;

    if (!endAt.isAfter(startAt)) return null;

    try {
      final election = await _elections.createDraftElection(
        organizationId:   orgId,
        ownerId:          uid,
        title:            title,
        description:      description,
        startAt:          startAt,
        endAt:            endAt,
        hideLiveResults:  hideLiveResults,
      );
      emit(state.copyWith(current: election));
      await refreshAll();
      return election;
    } on PostgrestException {
      return null;
    }
  }

  Future<bool> openElection(String electionId) async {
    try {
      await _elections.openElection(electionId);
      await refreshAll();
      return true;
    } on PostgrestException {
      return false;
    }
  }

  Future<Map<String, dynamic>?> closeElection(String electionId) async {
    try {
      final res = await _elections.closeElection(electionId);
      await refreshAll();
      return res;
    } on PostgrestException {
      return null;
    }
  }

  Future<CandidateModel?> addCandidate({
    required String electionId,
    required String name,
    String? description,
    String? avatarUrl,
  }) async {
    try {
      return await _elections.addCandidate(
        electionId:  electionId,
        name:        name,
        description: description,
        avatarUrl:   avatarUrl,
      );
    } on PostgrestException {
      return null;
    }
  }

  Future<List<CandidateModel>> listCandidates(String electionId) =>
      _elections.listCandidates(electionId);

  Future<int> inviteVoters({
    required String electionId,
    required List<String> emails,
  }) =>
      _elections.inviteVoters(electionId: electionId, emails: emails);

  Future<List<Map<String, dynamic>>> listInvitedVoters(String electionId) =>
      _elections.listInvitedVoters(electionId);

  Future<bool> removeInvitation({
    required String electionId,
    required String email,
  }) async {
    try {
      await _elections.removeInvitation(electionId: electionId, email: email);
      return true;
    } on PostgrestException {
      return false;
    }
  }

  Future<int> countInvitedVoters(String electionId) =>
      _elections.countInvitedVoters(electionId);

  Future<int> countVotes(String electionId) =>
      _elections.countVotes(electionId);

  Future<Map<String, dynamic>?> castVote({
    required String electionId,
    required String candidateId,
  }) async {
    try {
      return await _elections.castVote(
        electionId:  electionId,
        candidateId: candidateId,
      );
    } on PostgrestException catch (e) {
      throw e.message;
    }
  }

  Future<Map<String, dynamic>> sendReminders(String electionId) =>
      _elections.sendReminders(electionId);

  static String humanizeElectionError(String code) {
    switch (code) {
      case 'not_owner':
        return 'Only the election owner can do that.';
      case 'invalid_status':
        return 'Election is not in a state that allows this action.';
      case 'already_closed':
        return 'This election is already closed.';
      case 'election_not_found':
        return 'Election could not be found.';
      default:
        return code;
    }
  }
}
