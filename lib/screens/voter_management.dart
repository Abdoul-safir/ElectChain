import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../controllers/election_controller.dart';
import '../models/election_model.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';

class VoterManagement extends StatefulWidget {
  final ElectionModel election;

  const VoterManagement({super.key, required this.election});

  @override
  State<VoterManagement> createState() => _VoterManagementState();
}

class _VoterManagementState extends State<VoterManagement> {
  late final ElectionController _controller;
  List<Map<String, dynamic>> _voters = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _controller = Get.find<ElectionController>();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    try {
      final rows = await _controller.listInvitedVoters(widget.election.id);
      if (!mounted) return;
      setState(() {
        _voters  = rows;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      Get.snackbar('Could not load voters', e.toString());
    }
  }

  Future<void> _onAddVoter() async {
    final controller = TextEditingController();
    final email = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add a voter'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Email',
            hintText: 'voter@example.com',
            prefixIcon: Icon(Icons.mail_outline_rounded),
          ),
          onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (email == null || email.isEmpty) return;

    final added = await _controller.inviteVoters(
      electionId: widget.election.id,
      emails:     [email],
    );
    if (added == 0) {
      Get.snackbar('No invitation added',
          'Email may be invalid or already invited.');
    } else {
      Get.snackbar('Invitation added', email);
      _refresh();
    }
  }

  Future<void> _onRemove(String email, bool hasVoted) async {
    if (hasVoted) {
      Get.snackbar('Cannot remove',
          'This voter has already cast a ballot.');
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove invitation?'),
        content: Text(
          'Remove $email from this election? They will not be able to vote.',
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

    final ok = await _controller.removeInvitation(
      electionId: widget.election.id,
      email:      email,
    );
    if (ok) _refresh();
  }

  Future<void> _onSendReminder() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Send reminders?'),
        content: const Text(
          'Send an email to every invited voter who has not yet cast a ballot.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    Get.snackbar('Sending…', 'Triggering the reminder Edge Function.',
        snackPosition: SnackPosition.BOTTOM);

    try {
      final res = await Supabase.instance.client.functions.invoke(
        'send-reminder',
        body: {'election_id': widget.election.id},
      );
      final data = res.data is Map
          ? Map<String, dynamic>.from(res.data as Map) : {};
      final err  = data['error'] as String?;

      if (err != null) {
        Get.snackbar('Reminder failed', _humanizeFunctionError(err),
            snackPosition: SnackPosition.BOTTOM);
        return;
      }

      final sent   = data['sent']   as int? ?? 0;
      final failed = data['failed'] as int? ?? 0;
      if (sent == 0 && failed == 0) {
        Get.snackbar('No reminders sent',
            (data['message'] as String?) ?? 'No pending voters to remind.',
            snackPosition: SnackPosition.BOTTOM);
      } else {
        Get.snackbar('Reminders sent',
            '$sent delivered${failed > 0 ? ", $failed failed" : ""}.',
            snackPosition: SnackPosition.BOTTOM);
      }
    } on FunctionException catch (e) {
      Get.snackbar('Reminder failed',
          _humanizeFunctionError(e.details?.toString() ?? e.toString()),
          snackPosition: SnackPosition.BOTTOM);
    } catch (e) {
      Get.snackbar('Reminder failed', e.toString(),
          snackPosition: SnackPosition.BOTTOM);
    }
  }

  String _humanizeFunctionError(String code) => switch (code) {
        'email_provider_not_configured' =>
            'Set RESEND_API_KEY and REMINDER_FROM_EMAIL on the Edge Function first.',
        'not_owner'          => 'Only the election owner can send reminders.',
        'election_not_found' => 'Election no longer exists.',
        'unauthenticated'    => 'Session expired. Please sign in again.',
        _                    => code,
      };

  @override
  Widget build(BuildContext context) {
    final voted   = _voters.where((v) => v['voted_at'] != null).length;
    final invited = _voters.length;
    final pending = invited - voted;

    return Scaffold(
      appBar: AppBar(
        title: Text('Voters · ${widget.election.title}'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _refresh,
          ),
        ],
      ),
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
                      child: Row(
                        children: [
                          Expanded(child: AppMetricCard(
                            icon: Icons.mail_outline_rounded,
                            label: 'Invited',
                            value: '$invited',
                          )),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(child: AppMetricCard(
                            icon: Icons.check_circle_outline_rounded,
                            label: 'Voted',
                            value: '$voted',
                            accent: AppColors.success,
                          )),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(child: AppMetricCard(
                            icon: Icons.schedule_rounded,
                            label: 'Pending',
                            value: '$pending',
                            accent: AppColors.warning,
                          )),
                        ],
                      ),
                    ),
                  ),
                  if (pending > 0 && widget.election.isOpen)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, AppSpacing.sm),
                        child: OutlinedButton.icon(
                          onPressed: _onSendReminder,
                          icon: const Icon(Icons.send_outlined),
                          label: Text('Send reminder to $pending non-voter${pending == 1 ? '' : 's'}'),
                        ),
                      ),
                    ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
                      child: AppSectionTitle(
                        title: 'Voter roster',
                        subtitle: invited == 0
                            ? 'No voters yet'
                            : '$invited invited · $voted voted · $pending pending',
                      ),
                    ),
                  ),
                  if (_voters.isEmpty)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: AppEmptyState(
                        icon: Icons.mail_outline_rounded,
                        title: 'No voters invited yet',
                        message:
                          'Tap "Add voter" to invite people one at a time, '
                          'or use the bulk CSV import from the election setup screen.',
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, 110),
                      sliver: SliverList.separated(
                        itemCount: _voters.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) => _VoterTile(
                          row: _voters[index],
                          onRemove: _onRemove,
                        ),
                      ),
                    ),
                ],
              ),
            ),
      floatingActionButton: widget.election.isClosed
          ? null
          : FloatingActionButton.extended(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 1,
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Add voter'),
              onPressed: _onAddVoter,
            ),
    );
  }
}

class _VoterTile extends StatelessWidget {
  final Map<String, dynamic> row;
  final void Function(String email, bool hasVoted) onRemove;

  const _VoterTile({required this.row, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final email     = row['invited_email'] as String;
    final hasVoted  = row['voted_at'] != null;
    final signedUp  = row['voter_id'] != null;
    final invitedAt = DateTime.parse(row['invited_at'] as String).toLocal();
    final fmt       = DateFormat('d MMM y, HH:mm');

    final (badge, leadingIcon) = hasVoted
        ? (
            const AppStatusBadge(
              kind: AppStatusKind.success,
              icon: Icons.check_rounded,
              label: 'Voted',
            ),
            Icons.check_circle_outline_rounded,
          )
        : signedUp
            ? (
                const AppStatusBadge(
                  kind: AppStatusKind.info,
                  icon: Icons.person_outline_rounded,
                  label: 'Signed up',
                ),
                Icons.person_outline_rounded,
              )
            : (
                const AppStatusBadge(
                  kind: AppStatusKind.warning,
                  icon: Icons.mail_outline_rounded,
                  label: 'Invited',
                ),
                Icons.mail_outline_rounded,
              );

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      child: Row(
        children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(
              color: AppColors.primarySurface,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(leadingIcon,
                size: 18, color: AppColors.primary),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  email,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  hasVoted
                      ? 'Voted ${fmt.format(DateTime.parse(row['voted_at'] as String).toLocal())}'
                      : 'Invited ${fmt.format(invitedAt)}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          badge,
          if (!hasVoted)
            IconButton(
              tooltip: 'Remove',
              icon: const Icon(Icons.close_rounded, size: 18),
              color: AppColors.textMuted,
              onPressed: () => onRemove(email, hasVoted),
            ),
        ],
      ),
    );
  }
}
