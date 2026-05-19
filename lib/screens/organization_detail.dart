import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../controllers/organization_controller.dart';
import '../models/organization_model.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';

class OrganizationDetail extends StatefulWidget {
  final String organizationId;

  const OrganizationDetail({super.key, required this.organizationId});

  @override
  State<OrganizationDetail> createState() => _OrganizationDetailState();
}

class _OrganizationDetailState extends State<OrganizationDetail> {
  late final OrganizationController _controller;
  List<OrganizationMemberModel> _members = const [];
  List<OrganizationInviteModel> _invites = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _controller = Get.find<OrganizationController>();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        _controller.listMembers(widget.organizationId),
        _controller.listInvitations(widget.organizationId),
      ]);
      if (!mounted) return;
      setState(() {
        _members = results[0] as List<OrganizationMemberModel>;
        _invites = results[1] as List<OrganizationInviteModel>;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      Get.snackbar('Could not load organization', e.toString());
    }
  }

  Future<void> _onInvite(OrganizationModel org) async {
    final result = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (ctx) => _InviteSheet(
        controller: _controller, organizationId: org.id),
    );
    if (result != null && result > 0) {
      _refresh();
    }
  }

  Future<void> _onRevoke(String email) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Revoke invitation?'),
        content: Text(
            '$email will no longer be invited to join this organization.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Revoke'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final ok = await _controller.revokeInvitation(
      orgId: widget.organizationId, email: email);
    if (ok) _refresh();
  }

  Future<void> _onRemoveMember(OrganizationMemberModel m) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove member?'),
        content: Text(
          'Remove ${m.name ?? m.userId} from this organization? They will lose '
          'access to future elections unless invited individually.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final ok = await _controller.removeMember(
      orgId: widget.organizationId, userId: m.userId);
    if (ok) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final org = _controller.byId(widget.organizationId);
      if (org == null) {
        return Scaffold(
          appBar: AppBar(title: const Text('Organization')),
          body: const Center(child: CircularProgressIndicator()),
        );
      }

      final amAdmin = org.amAdmin;
      final pendingInvites = _invites.where((i) => i.isPending).toList();

      return Scaffold(
        appBar: AppBar(title: Text(org.name)),
        floatingActionButton: amAdmin
            ? FloatingActionButton.extended(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 1,
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Invite member'),
                onPressed: () => _onInvite(org),
              )
            : null,
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _refresh,
                color: AppColors.primary,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
                        child: _HeaderCard(org: org, memberCount: _members.length),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.sm),
                        child: AppSectionTitle(
                          title: 'Members',
                          subtitle: '${_members.length} active',
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, AppSpacing.sm),
                      sliver: SliverList.separated(
                        itemCount: _members.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, i) => _MemberTile(
                          member: _members[i],
                          canRemove: amAdmin && !_members[i].role.isOwner,
                          onRemove: _onRemoveMember,
                        ),
                      ),
                    ),
                    if (amAdmin) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
                          child: AppSectionTitle(
                            title: 'Pending invitations',
                            subtitle: pendingInvites.isEmpty
                                ? 'No pending invitations'
                                : '${pendingInvites.length} awaiting signup',
                          ),
                        ),
                      ),
                      if (pendingInvites.isEmpty)
                        const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, AppSpacing.xxl),
                            child: AppNoticeBanner(
                              icon: Icons.mail_outline_rounded,
                              kind: AppStatusKind.info,
                              message:
                                'Invited people who have not yet signed up '
                                'will appear here. They become members '
                                'automatically when they create an account '
                                'with the invited email.',
                            ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, 110),
                          sliver: SliverList.separated(
                            itemCount: pendingInvites.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: AppSpacing.sm),
                            itemBuilder: (context, i) => _InviteTile(
                              invite: pendingInvites[i],
                              onRevoke: _onRevoke,
                            ),
                          ),
                        ),
                    ] else
                      const SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, AppSpacing.xxl),
                        sliver: SliverToBoxAdapter(child: SizedBox.shrink()),
                      ),
                  ],
                ),
              ),
      );
    });
  }
}

class _HeaderCard extends StatelessWidget {
  final OrganizationModel org;
  final int memberCount;
  const _HeaderCard({required this.org, required this.memberCount});

  @override
  Widget build(BuildContext context) {
    final created = DateFormat('d MMM y').format(org.createdAt.toLocal());
    final role = org.myRole?.label ?? 'Member';
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44, height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: const Icon(Icons.business_rounded,
                    color: Colors.white, size: 22),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      org.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    if (org.slug != null)
                      Text(
                        org.slug!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textMuted,
                          fontFamily: 'monospace',
                        ),
                      ),
                  ],
                ),
              ),
              AppStatusBadge(
                kind: org.amAdmin ? AppStatusKind.info : AppStatusKind.neutral,
                icon: org.amAdmin ? Icons.shield_outlined : Icons.person_outline_rounded,
                label: role,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              const Icon(Icons.group_outlined, size: 14, color: AppColors.textMuted),
              const SizedBox(width: AppSpacing.xs),
              Text(
                '$memberCount member${memberCount == 1 ? '' : 's'}',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              const Icon(Icons.event_outlined, size: 14, color: AppColors.textMuted),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Since $created',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  final OrganizationMemberModel member;
  final bool canRemove;
  final void Function(OrganizationMemberModel) onRemove;

  const _MemberTile({
    required this.member,
    required this.canRemove,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final initials = (member.name?.isNotEmpty ?? false)
        ? member.name!.split(' ').take(2).map((p) => p[0].toUpperCase()).join()
        : member.userId.substring(0, 2).toUpperCase();

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      child: Row(
        children: [
          Container(
            width: 38, height: 38,
            decoration: BoxDecoration(
              color: AppColors.primarySurface,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Center(
              child: Text(
                initials,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                  fontSize: 12.5,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              member.name ?? 'Unnamed user',
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          AppStatusBadge(
            kind: member.role.isOwner
                ? AppStatusKind.success
                : member.role.isAdmin
                    ? AppStatusKind.info
                    : AppStatusKind.neutral,
            icon: member.role.isAdmin
                ? Icons.shield_outlined
                : Icons.person_outline_rounded,
            label: member.role.label,
          ),
          if (canRemove)
            IconButton(
              tooltip: 'Remove',
              icon: const Icon(Icons.close_rounded, size: 18),
              color: AppColors.textMuted,
              onPressed: () => onRemove(member),
            ),
        ],
      ),
    );
  }
}

class _InviteTile extends StatelessWidget {
  final OrganizationInviteModel invite;
  final void Function(String email) onRevoke;

  const _InviteTile({required this.invite, required this.onRevoke});

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('d MMM y, HH:mm');
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      child: Row(
        children: [
          Container(
            width: 38, height: 38,
            decoration: BoxDecoration(
              color: AppColors.warningSurface,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: const Icon(Icons.mail_outline_rounded,
                size: 18, color: AppColors.warning),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  invite.invitedEmail,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  'Invited ${fmt.format(invite.invitedAt.toLocal())}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          AppStatusBadge(
            kind: AppStatusKind.warning,
            icon: Icons.schedule_rounded,
            label: invite.role.label,
          ),
          IconButton(
            tooltip: 'Revoke',
            icon: const Icon(Icons.close_rounded, size: 18),
            color: AppColors.textMuted,
            onPressed: () => onRevoke(invite.invitedEmail),
          ),
        ],
      ),
    );
  }
}

class _InviteSheet extends StatefulWidget {
  final OrganizationController controller;
  final String                 organizationId;

  const _InviteSheet({required this.controller, required this.organizationId});

  @override
  State<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends State<_InviteSheet> {
  final _ctrl = TextEditingController();
  OrgRole _role = OrgRole.member;
  bool _submitting = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  List<String> _parseEmails(String raw) {
    return raw
        .split(RegExp(r'[\s,;]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  Future<void> _submit() async {
    final emails = _parseEmails(_ctrl.text);
    if (emails.isEmpty) {
      Get.snackbar('Nothing to invite', 'Type at least one email.');
      return;
    }
    setState(() => _submitting = true);
    final (added, skipped) = await widget.controller.inviteMembers(
      orgId: widget.organizationId,
      emails: emails,
      role: _role,
    );
    if (mounted) setState(() => _submitting = false);
    if (added > 0) {
      Get.snackbar('Invitations sent',
          '$added invitation(s) created${skipped > 0 ? ", $skipped skipped" : ""}.');
    } else if (skipped > 0) {
      Get.snackbar('Nothing added',
          '$skipped email(s) were malformed or already invited.');
    }
    Navigator.of(context).pop(added);
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, AppSpacing.lg + inset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36, height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderStrong,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const Text(
            'Invite members',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          const Text(
            'Members are automatically eligible to vote in every election this '
            'organization opens. Admins can manage members and create elections.',
            style: TextStyle(
              fontSize: 13, color: AppColors.textMuted, height: 1.4),
          ),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: _ctrl,
            maxLines: 6,
            minLines: 3,
            style: const TextStyle(fontSize: 14),
            decoration: const InputDecoration(
              hintText: 'alice@example.com\nbob@example.com',
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          SegmentedButton<OrgRole>(
            segments: const [
              ButtonSegment(
                value: OrgRole.member,
                icon: Icon(Icons.person_outline_rounded),
                label: Text('Member'),
              ),
              ButtonSegment(
                value: OrgRole.admin,
                icon: Icon(Icons.shield_outlined),
                label: Text('Admin'),
              ),
            ],
            selected: {_role},
            onSelectionChanged: (s) => setState(() => _role = s.first),
            style: const ButtonStyle(
              visualDensity: VisualDensity.compact,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          ElevatedButton.icon(
            onPressed: _submitting ? null : _submit,
            icon: _submitting
                ? const SizedBox(
                    height: 18, width: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Icon(Icons.send_outlined),
            label: const Text('Send invitations'),
          ),
        ],
      ),
    );
  }
}
