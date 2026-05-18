import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../controllers/election_controller.dart';
import '../models/election_model.dart';

/// Organizer-only screen for managing the voter roster of an election.
///
/// Shows each invited voter with one of three statuses:
///   - Voted     (election_voters.voted_at is non-null)
///   - Signed up (voter_id is non-null but voted_at is null)
///   - Invited   (voter_id is null — the voter hasn't created an account yet)
///
/// Never reveals which candidate any voter chose. The cast_vote SECURITY DEFINER
/// function stamps voted_at; the votes table itself stays unreadable.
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
    final email = await Get.dialog<String>(
      AlertDialog(
        title: const Text('Add a voter'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            hintText: 'voter@example.com',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (v) => Get.back(result: v.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Get.back<String>(), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Get.back(result: controller.text.trim()),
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
      Get.snackbar('No invitation added', 'Email may be invalid or already invited.');
    } else {
      Get.snackbar('Invitation added', email);
      _refresh();
    }
  }

  Future<void> _onRemove(String email, bool hasVoted) async {
    if (hasVoted) {
      Get.snackbar('Cannot remove',
          'This voter has already cast a ballot. Removing them now would corrupt the count.');
      return;
    }
    final confirm = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Remove invitation?'),
        content: Text('Remove $email from this election? They will not be able to vote.'),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Get.back(result: true),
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
    final confirm = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Send reminders?'),
        content: const Text(
          'Send an email to every invited voter who has not yet cast a ballot. '
          'Requires RESEND_API_KEY and REMINDER_FROM_EMAIL secrets to be set '
          'on the send-reminder Edge Function.',
        ),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Get.back(result: true), child: const Text('Send')),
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
      final data = res.data is Map ? Map<String, dynamic>.from(res.data as Map) : {};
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
      Get.snackbar('Reminder failed', _humanizeFunctionError(e.details?.toString() ?? e.toString()),
          snackPosition: SnackPosition.BOTTOM);
    } catch (e) {
      Get.snackbar('Reminder failed', e.toString(),
          snackPosition: SnackPosition.BOTTOM);
    }
  }

  String _humanizeFunctionError(String code) => switch (code) {
        'email_provider_not_configured' =>
            'Set RESEND_API_KEY and REMINDER_FROM_EMAIL on the Edge Function first.',
        'not_owner'            => 'Only the election owner can send reminders.',
        'election_not_found'   => 'Election no longer exists.',
        'unauthenticated'      => 'Session expired. Please sign in again.',
        _                      => code,
      };

  @override
  Widget build(BuildContext context) {
    final voted   = _voters.where((v) => v['voted_at'] != null).length;
    final invited = _voters.length;
    final pending = invited - voted;

    return Scaffold(
      appBar: AppBar(
        title: Text('Voters · ${widget.election.title}'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _refresh,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(child: _Metric(icon: Icons.mail,        label: 'Invited',  value: '$invited')),
                const SizedBox(width: 8),
                Expanded(child: _Metric(icon: Icons.check_circle, label: 'Voted',    value: '$voted', color: Colors.green)),
                const SizedBox(width: 8),
                Expanded(child: _Metric(icon: Icons.schedule,    label: 'Pending',  value: '$pending', color: Colors.orange)),
              ],
            ),
          ),
          if (pending > 0 && widget.election.isOpen)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _onSendReminder,
                  icon: const Icon(Icons.send),
                  label: Text('Send reminder to $pending non-voters'),
                ),
              ),
            ),
          const SizedBox(height: 8),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _voters.isEmpty
                    ? const _Empty()
                    : RefreshIndicator(
                        onRefresh: _refresh,
                        child: ListView.separated(
                          padding: const EdgeInsets.all(12),
                          itemCount: _voters.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 6),
                          itemBuilder: (context, index) =>
                              _VoterTile(
                                row:        _voters[index],
                                onRemove:   _onRemove,
                              ),
                        ),
                      ),
          ),
        ],
      ),
      floatingActionButton: widget.election.isClosed
          ? null
          : FloatingActionButton.extended(
              backgroundColor: Colors.indigo,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.person_add),
              label: const Text('Add voter'),
              onPressed: _onAddVoter,
            ),
    );
  }
}

class _Metric extends StatelessWidget {
  final IconData icon;
  final String   label;
  final String   value;
  final Color?   color;

  const _Metric({
    required this.icon,
    required this.label,
    required this.value,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? Colors.indigo;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: c, size: 18),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.black54)),
          Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        ],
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
    final fmt       = DateFormat('yyyy-MM-dd HH:mm');

    final (label, color, icon) = hasVoted
        ? ('Voted',     Colors.green,    Icons.check_circle)
        : signedUp
            ? ('Signed up', Colors.indigo, Icons.person)
            : ('Invited',   Colors.orange, Icons.mail_outline);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        leading: Icon(icon, color: color),
        title: Text(email),
        subtitle: Text(
          hasVoted
              ? 'Voted ${fmt.format(DateTime.parse(row['voted_at'] as String).toLocal())}'
              : 'Invited ${fmt.format(invitedAt)}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                border: Border.all(color: color),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(label,
                  style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold)),
            ),
            if (!hasVoted)
              IconButton(
                tooltip: 'Remove',
                icon: const Icon(Icons.delete_outline, size: 20),
                onPressed: () => onRemove(email, hasVoted),
              ),
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.mail_outline, size: 80, color: Colors.indigo.shade300),
            const SizedBox(height: 16),
            const Text(
              'No voters invited yet',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Tap “Add voter” to invite people one at a time, '
              'or use the bulk CSV import from the election setup screen.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}
