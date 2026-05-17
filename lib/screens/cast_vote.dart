import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../controllers/election_controller.dart';
import '../models/candidate_model.dart';
import '../models/election_model.dart';
import 'vote_receipt.dart';

class CastVote extends StatefulWidget {
  final ElectionModel election;

  const CastVote({super.key, required this.election});

  @override
  State<CastVote> createState() => _CastVoteState();
}

class _CastVoteState extends State<CastVote> {
  late final ElectionController _controller;
  CandidateModel? _selected;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _controller = Get.isRegistered<ElectionController>()
        ? Get.find<ElectionController>()
        : Get.put(ElectionController(), permanent: true);
  }

  Future<void> _confirmAndCast(CandidateModel candidate) async {
    final confirm = await Get.dialog<bool>(
      AlertDialog(
        title: const ListTile(
          leading: Icon(Icons.warning_amber, color: Colors.orange, size: 36),
          title: Text('Confirm your vote'),
          subtitle: Text('You cannot change this after confirmation.'),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 48,
                backgroundColor: Colors.indigo.shade100,
                backgroundImage: (candidate.avatarUrl?.isNotEmpty ?? false)
                    ? NetworkImage(candidate.avatarUrl!) : null,
                child: (candidate.avatarUrl?.isEmpty ?? true)
                    ? const Icon(Icons.person, size: 48) : null,
              ),
              const SizedBox(height: 12),
              Text(candidate.name,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              if (candidate.description?.isNotEmpty ?? false) ...[
                const SizedBox(height: 4),
                Text(candidate.description!, textAlign: TextAlign.center),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
          ElevatedButton.icon(
            onPressed: () => Get.back(result: true),
            icon: const Icon(Icons.how_to_vote),
            label: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() => _submitting = true);
    try {
      final result = await Supabase.instance.client.rpc(
        'cast_vote',
        params: {
          'p_election_id':  widget.election.id,
          'p_candidate_id': candidate.id,
        },
      );
      final map = Map<String, dynamic>.from(result as Map);
      final receipt = map['receipt_token'] as String;
      final castAt  = DateTime.parse(map['cast_at'] as String);
      Get.off(() => VoteReceiptScreen(
            election:     widget.election,
            candidate:    candidate,
            receiptToken: receipt,
            castAt:       castAt,
          ));
    } on PostgrestException catch (e) {
      _showVoteError(e.message);
    } catch (e) {
      _showVoteError(e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showVoteError(String code) {
    final (title, message) = switch (code) {
      'already_voted'     => ('Already voted',     'You have already voted in this election.'),
      'not_eligible'      => ('Not on voter list', 'You are not on the voter list for this election. Contact the organizer.'),
      'outside_window'    => ('Voting closed',     'Voting is not currently open. Window: ${widget.election.startAt.toLocal()} → ${widget.election.endAt.toLocal()}.'),
      'election_not_open' => ('Not open yet',      'The organizer has not opened this election yet.'),
      'election_not_found'=> ('Election not found','That election no longer exists.'),
      'candidate_invalid' => ('Invalid candidate', 'That candidate is not part of this election.'),
      'unauthenticated'   => ('Please sign in',    'Your session expired. Sign in again.'),
      _                   => ('Could not cast vote', code),
    };
    Get.dialog(
      AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [TextButton(onPressed: Get.back, child: const Text('OK'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.election.title),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<List<CandidateModel>>(
        stream: _controller.watchCandidates(widget.election.id),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final candidates = snapshot.data ?? const <CandidateModel>[];
          if (candidates.isEmpty) {
            return const Center(child: Text('No candidates in this election yet.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: candidates.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final c = candidates[index];
              final isSelected = _selected?.id == c.id;
              return Material(
                color: isSelected ? Colors.indigo.shade50 : Colors.white,
                shape: RoundedRectangleBorder(
                  side: BorderSide(
                    color: isSelected ? Colors.indigo : Colors.transparent,
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    radius: 28,
                    backgroundColor: Colors.indigo.shade100,
                    backgroundImage: (c.avatarUrl?.isNotEmpty ?? false)
                        ? NetworkImage(c.avatarUrl!) : null,
                    child: (c.avatarUrl?.isEmpty ?? true)
                        ? const Icon(Icons.person) : null,
                  ),
                  title: Text(c.name,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  subtitle: c.description == null
                      ? null
                      : Text(c.description!, maxLines: 2, overflow: TextOverflow.ellipsis),
                  onTap: _submitting ? null : () {
                    setState(() => _selected = c);
                  },
                ),
              );
            },
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: (_selected == null || _submitting)
                  ? null
                  : () => _confirmAndCast(_selected!),
              icon: _submitting
                  ? const SizedBox(
                      height: 16, width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.how_to_vote),
              label: Text(_selected == null
                  ? 'Select a candidate'
                  : 'Cast vote for ${_selected!.name}'),
            ),
          ),
        ),
      ),
    );
  }
}
