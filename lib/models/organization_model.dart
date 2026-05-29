enum OrgRole { owner, admin, member }

OrgRole orgRoleFromString(String s) {
  switch (s) {
    case 'owner':  return OrgRole.owner;
    case 'admin':  return OrgRole.admin;
    default:       return OrgRole.member;
  }
}

extension OrgRoleX on OrgRole {
  bool get isAdmin => this == OrgRole.owner || this == OrgRole.admin;
  bool get isOwner => this == OrgRole.owner;
  String get label {
    switch (this) {
      case OrgRole.owner:  return 'Owner';
      case OrgRole.admin:  return 'Admin';
      case OrgRole.member: return 'Member';
    }
  }
}

class OrganizationModel {
  final String  id;
  final String  name;
  final String? slug;
  final DateTime createdAt;

  /// Role of the *current* signed-in user in this organization.
  /// Populated by OrganizationController; null when unknown.
  final OrgRole? myRole;

  /// Convenience: cached member count, when the query joined it in.
  final int? memberCount;

  const OrganizationModel({
    required this.id,
    required this.name,
    this.slug,
    required this.createdAt,
    this.myRole,
    this.memberCount,
  });

  factory OrganizationModel.fromJson(
    Map<String, dynamic> json, {
    OrgRole? myRole,
    int?     memberCount,
  }) {
    return OrganizationModel(
      id:          json['id']         as String,
      name:        json['name']       as String,
      slug:        json['slug']       as String?,
      createdAt:   DateTime.parse(json['created_at'] as String),
      myRole:      myRole,
      memberCount: memberCount,
    );
  }

  bool get amAdmin => myRole?.isAdmin ?? false;
  bool get amOwner => myRole?.isOwner ?? false;
}

class OrganizationMemberModel {
  final String  organizationId;
  final String  userId;
  final OrgRole role;
  final DateTime joinedAt;
  final String? name;
  final String? email;

  const OrganizationMemberModel({
    required this.organizationId,
    required this.userId,
    required this.role,
    required this.joinedAt,
    this.name,
    this.email,
  });
}

class OrganizationInviteModel {
  final String   organizationId;
  final String   invitedEmail;
  final String?  invitedName;
  final OrgRole  role;
  final DateTime invitedAt;
  final DateTime? acceptedAt;

  const OrganizationInviteModel({
    required this.organizationId,
    required this.invitedEmail,
    this.invitedName,
    required this.role,
    required this.invitedAt,
    this.acceptedAt,
  });

  String get displayLabel =>
      (invitedName?.trim().isNotEmpty ?? false) ? invitedName!.trim() : invitedEmail;

  factory OrganizationInviteModel.fromJson(Map<String, dynamic> json) {
    return OrganizationInviteModel(
      organizationId: json['organization_id'] as String,
      invitedEmail:   json['invited_email']   as String,
      invitedName:    json['invited_name']    as String?,
      role:           orgRoleFromString(json['role'] as String),
      invitedAt:      DateTime.parse(json['invited_at'] as String),
      acceptedAt:     json['accepted_at'] == null
                          ? null
                          : DateTime.parse(json['accepted_at'] as String),
    );
  }

  bool get isPending => acceptedAt == null;
}
