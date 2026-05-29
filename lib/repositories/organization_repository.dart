import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/organization_model.dart';
import '../utils/member_invite_csv.dart';

class OrganizationRepository {
  OrganizationRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String? get _uid => _client.auth.currentUser?.id;

  Future<List<OrganizationModel>> listMine() async {
    final uid = _uid;
    if (uid == null) return const [];

    final memberRows = await _client
        .from('organization_members')
        .select('role, organizations:organization_id (id, name, slug, created_at)')
        .eq('user_id', uid);

    final list = <OrganizationModel>[];
    for (final row in (memberRows as List)) {
      final m = row as Map<String, dynamic>;
      final org = m['organizations'] as Map<String, dynamic>?;
      if (org == null) continue;
      list.add(OrganizationModel.fromJson(
        org,
        myRole: orgRoleFromString(m['role'] as String),
      ));
    }
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    final orgIds = list.map((o) => o.id).toList();
    final counts = <String, int>{};
    if (orgIds.isNotEmpty) {
      final rows = await _client
          .from('organization_members')
          .select('organization_id')
          .inFilter('organization_id', orgIds);
      for (final r in (rows as List)) {
        final id = (r as Map)['organization_id'] as String;
        counts[id] = (counts[id] ?? 0) + 1;
      }
    }

    return list
        .map((o) => OrganizationModel(
              id:          o.id,
              name:        o.name,
              slug:        o.slug,
              createdAt:   o.createdAt,
              myRole:      o.myRole,
              memberCount: counts[o.id] ?? 0,
            ))
        .toList();
  }

  Future<OrganizationModel> create({
    required String name,
    String? slug,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Not signed in');

    final row = await _client
        .from('organizations')
        .insert({
          'name': name,
          if (slug != null && slug.isNotEmpty) 'slug': slug,
        })
        .select()
        .single();

    await _client.from('organization_members').insert({
      'organization_id': row['id'],
      'user_id':         uid,
      'role':            'owner',
    });

    return OrganizationModel.fromJson(row, myRole: OrgRole.owner, memberCount: 1);
  }

  Future<List<OrganizationMemberModel>> listMembers(String orgId) async {
    final rows = await _client
        .from('organization_members')
        .select('user_id, role, joined_at, profiles:user_id (name)')
        .eq('organization_id', orgId)
        .order('joined_at', ascending: true);

    return (rows as List).map((r) {
      final m = r as Map<String, dynamic>;
      final profile = m['profiles'] as Map<String, dynamic>?;
      return OrganizationMemberModel(
        organizationId: orgId,
        userId:         m['user_id'] as String,
        role:           orgRoleFromString(m['role'] as String),
        joinedAt:       DateTime.parse(m['joined_at'] as String),
        name:           profile?['name'] as String?,
      );
    }).toList();
  }

  Future<List<OrganizationInviteModel>> listInvitations(String orgId) async {
    final rows = await _client
        .from('organization_invitations')
        .select(
          'organization_id, invited_email, invited_name, role, invited_at, accepted_at',
        )
        .eq('organization_id', orgId)
        .order('invited_at', ascending: false);
    return (rows as List)
        .map((r) => OrganizationInviteModel.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  Future<(int added, int skipped)> inviteMembers({
    required String orgId,
    required List<OrgMemberInvite> invites,
    OrgRole role = OrgRole.member,
  }) async {
    final uid = _uid;
    if (uid == null) return (0, invites.length);

    final roleStr = role == OrgRole.admin ? 'admin' : 'member';
    final valid = <OrgMemberInvite>[];
    final seen = <String>{};

    for (final inv in invites) {
      final email = inv.email.trim().toLowerCase();
      if (!isValidInviteEmail(email) || seen.contains(email)) continue;
      seen.add(email);
      valid.add(OrgMemberInvite(
        email: email,
        name:  inv.name?.trim().isNotEmpty == true ? inv.name!.trim() : null,
      ));
    }

    if (valid.isEmpty) return (0, invites.length);

    final rows = valid
        .map((inv) => {
              'organization_id': orgId,
              'invited_email':   inv.email,
              'invited_by':      uid,
              'role':            roleStr,
              if (inv.name != null) 'invited_name': inv.name,
            })
        .toList();

    await _client.from('organization_invitations').upsert(
          rows,
          onConflict: 'organization_id,invited_email',
        );
    return (valid.length, invites.length - valid.length);
  }

  Future<void> revokeInvitation({
    required String orgId,
    required String email,
  }) async {
    await _client
        .from('organization_invitations')
        .delete()
        .eq('organization_id', orgId)
        .eq('invited_email', email.toLowerCase());
  }

  Future<void> removeMember({
    required String orgId,
    required String userId,
  }) async {
    await _client
        .from('organization_members')
        .delete()
        .eq('organization_id', orgId)
        .eq('user_id', userId);
  }
}
