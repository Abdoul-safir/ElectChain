import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/organization_model.dart';

class OrganizationController extends GetxController {
  final SupabaseClient _supabase = Supabase.instance.client;

  final RxList<OrganizationModel> organizations = <OrganizationModel>[].obs;
  final RxBool loading = false.obs;

  String? get _uid => _supabase.auth.currentUser?.id;

  Future<void> loadAll() async {
    final uid = _uid;
    if (uid == null) {
      organizations.clear();
      return;
    }
    loading.value = true;
    try {
      // Pull membership rows + joined organization details.
      final memberRows = await _supabase
          .from('organization_members')
          .select('role, organizations:organization_id (id, name, slug, created_at)')
          .eq('user_id', uid);

      final list = <OrganizationModel>[];
      for (final row in (memberRows as List)) {
        final org = (row as Map)['organizations'] as Map<String, dynamic>?;
        if (org == null) continue;
        list.add(OrganizationModel.fromJson(
          org,
          myRole: orgRoleFromString(row['role'] as String),
        ));
      }
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

      // Annotate member count per org (single query then group).
      final orgIds = list.map((o) => o.id).toList();
      final Map<String, int> counts = {};
      if (orgIds.isNotEmpty) {
        final rows = await _supabase
            .from('organization_members')
            .select('organization_id')
            .inFilter('organization_id', orgIds);
        for (final r in (rows as List)) {
          final id = (r as Map)['organization_id'] as String;
          counts[id] = (counts[id] ?? 0) + 1;
        }
      }
      organizations.assignAll(list.map((o) => OrganizationModel(
            id:          o.id,
            name:        o.name,
            slug:        o.slug,
            createdAt:   o.createdAt,
            myRole:      o.myRole,
            memberCount: counts[o.id] ?? 0,
          )));
    } on PostgrestException catch (e) {
      Get.snackbar('Could not load organizations', e.message);
    } finally {
      loading.value = false;
    }
  }

  Future<OrganizationModel?> createOrganization({
    required String name,
    String? slug,
  }) async {
    final uid = _uid;
    if (uid == null) return null;
    try {
      final row = await _supabase
          .from('organizations')
          .insert({
            'name': name,
            if (slug != null && slug.isNotEmpty) 'slug': slug,
          })
          .select()
          .single();

      await _supabase.from('organization_members').insert({
        'organization_id': row['id'],
        'user_id':         uid,
        'role':            'owner',
      });

      await loadAll();
      return OrganizationModel.fromJson(row, myRole: OrgRole.owner, memberCount: 1);
    } on PostgrestException catch (e) {
      Get.snackbar('Could not create organization', e.message);
      return null;
    }
  }

  Future<List<OrganizationMemberModel>> listMembers(String orgId) async {
    final rows = await _supabase
        .from('organization_members')
        .select('user_id, role, joined_at, profiles:user_id (name)')
        .eq('organization_id', orgId)
        .order('joined_at', ascending: true);

    return (rows as List).map((r) {
      final m = r as Map<String, dynamic>;
      final profile = m['profiles'] as Map<String, dynamic>?;
      return OrganizationMemberModel(
        organizationId: orgId,
        userId:         m['user_id']  as String,
        role:           orgRoleFromString(m['role'] as String),
        joinedAt:       DateTime.parse(m['joined_at'] as String),
        name:           profile?['name'] as String?,
      );
    }).toList();
  }

  Future<List<OrganizationInviteModel>> listInvitations(String orgId) async {
    final rows = await _supabase
        .from('organization_invitations')
        .select('organization_id, invited_email, role, invited_at, accepted_at')
        .eq('organization_id', orgId)
        .order('invited_at', ascending: false);
    return (rows as List)
        .map((r) => OrganizationInviteModel.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  /// Returns (added, skipped).
  /// "added" = invitations created. "skipped" = malformed or already-pending.
  Future<(int added, int skipped)> inviteMembers({
    required String orgId,
    required List<String> emails,
    OrgRole role = OrgRole.member,
  }) async {
    final uid = _uid;
    if (uid == null) return (0, emails.length);

    final cleaned = emails
        .map((e) => e.trim().toLowerCase())
        .where((e) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e))
        .toSet()
        .toList();

    if (cleaned.isEmpty) return (0, emails.length);

    final rows = cleaned
        .map((email) => {
              'organization_id': orgId,
              'invited_email':   email,
              'invited_by':      uid,
              'role':            role == OrgRole.admin ? 'admin' : 'member',
            })
        .toList();

    try {
      await _supabase.from('organization_invitations').upsert(
        rows,
        onConflict: 'organization_id,invited_email',
        ignoreDuplicates: true,
      );
      return (cleaned.length, emails.length - cleaned.length);
    } on PostgrestException catch (e) {
      Get.snackbar('Could not send invitations', e.message);
      return (0, emails.length);
    }
  }

  Future<bool> revokeInvitation({
    required String orgId,
    required String email,
  }) async {
    try {
      await _supabase
          .from('organization_invitations')
          .delete()
          .eq('organization_id', orgId)
          .eq('invited_email', email.toLowerCase());
      return true;
    } on PostgrestException catch (e) {
      Get.snackbar('Could not revoke invitation', e.message);
      return false;
    }
  }

  Future<bool> removeMember({
    required String orgId,
    required String userId,
  }) async {
    try {
      await _supabase
          .from('organization_members')
          .delete()
          .eq('organization_id', orgId)
          .eq('user_id', userId);
      return true;
    } on PostgrestException catch (e) {
      Get.snackbar('Could not remove member', e.message);
      return false;
    }
  }

  OrganizationModel? byId(String id) {
    for (final o in organizations) {
      if (o.id == id) return o;
    }
    return null;
  }
}
