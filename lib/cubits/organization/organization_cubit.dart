import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/organization_model.dart';
import '../../repositories/organization_repository.dart';
import '../../utils/member_invite_csv.dart';
import 'organization_state.dart';

class OrganizationCubit extends Cubit<OrganizationState> {
  OrganizationCubit(this._repo) : super(OrganizationState.initial);

  final OrganizationRepository _repo;

  void reset() => emit(OrganizationState.initial);

  Future<void> loadAll() async {
    emit(state.copyWith(loading: true));
    try {
      final list = await _repo.listMine();
      emit(state.copyWith(organizations: list, loading: false));
    } on PostgrestException {
      emit(state.copyWith(loading: false));
    }
  }

  Future<OrganizationModel?> createOrganization({
    required String name,
    String? slug,
  }) async {
    try {
      final org = await _repo.create(name: name, slug: slug);
      await loadAll();
      return org;
    } on PostgrestException {
      return null;
    }
  }

  Future<List<OrganizationMemberModel>> listMembers(String orgId) =>
      _repo.listMembers(orgId);

  Future<List<OrganizationInviteModel>> listInvitations(String orgId) =>
      _repo.listInvitations(orgId);

  Future<(int added, int skipped)> inviteMembers({
    required String orgId,
    required List<OrgMemberInvite> invites,
    OrgRole role = OrgRole.member,
  }) async {
    try {
      return await _repo.inviteMembers(orgId: orgId, invites: invites, role: role);
    } on PostgrestException {
      return (0, invites.length);
    }
  }

  Future<bool> revokeInvitation({
    required String orgId,
    required String email,
  }) async {
    try {
      await _repo.revokeInvitation(orgId: orgId, email: email);
      return true;
    } on PostgrestException {
      return false;
    }
  }

  Future<bool> removeMember({
    required String orgId,
    required String userId,
  }) async {
    try {
      await _repo.removeMember(orgId: orgId, userId: userId);
      return true;
    } on PostgrestException {
      return false;
    }
  }
}
