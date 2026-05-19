import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:printing/printing.dart';

import '../controllers/election_controller.dart';
import '../models/candidate_model.dart';
import '../models/election_model.dart';
import '../services/pdf_export_service.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';
import 'voter_management.dart';
import 'voter_results.dart' show ElectionStatusCard, TurnoutCard, ResultsCard, ResultRow;

class VoteDashboard extends StatefulWidget {
  final ElectionModel election;

  const VoteDashboard({super.key, required this.election});

  @override
  State<VoteDashboard> createState() => _VoteDashboardState();
}

class _VoteDashboardState extends State<VoteDashboard> {
  late final ElectionController _controller;
  int _invitedCount = 0;
  int _voteCount    = 0;
  bool _closing     = false;

  @override
  void initState() {
    super.initState();
    _controller = Get.find<ElectionController>();
    _refreshCounts();
  }

  Future<void> _refreshCounts() async {
    final results = await Future.wait([
      _controller.countInvitedVoters(widget.election.id),
      _controller.countVotes(widget.election.id),
    ]);
    if (!mounted) return;
    setState(() {
      _invitedCount = results[0];
      _voteCount    = results[1];
    });
  }

  Future<void> _onExportPdf(ElectionModel election) async {
    try {
      await Printing.layoutPdf(
        name: 'election-${election.title}-results.pdf',
        onLayout: (_) => PdfExportService.instance.buildElectionResults(
          election:     election,
          invitedCount: _invitedCount,
        ),
      );
    } catch (e) {
      Get.snackbar('Export failed', e.toString());
    }
  }

  Future<void> _onClose() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Close this election?'),
        content: const Text(
          'Closing freezes the current vote counts as the final result. '
          'No further votes can be cast. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Close election'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() => _closing = true);
    final result = await _controller.closeElection(widget.election.id);
    if (mounted) setState(() => _closing = false);
    if (result != null) {
      Get.snackbar('Election closed',
          'Final tally frozen at ${result['total_votes']} vote(s).',
          snackPosition: SnackPosition.BOTTOM);
      Get.back();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.election.title),
        actions: [
          IconButton(
            tooltip: 'Manage voters',
            icon: const Icon(Icons.people_outline_rounded),
            onPressed: () {
              Get.to(() => VoterManagement(election: widget.election))
                  ?.then((_) => _refreshCounts());
            },
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshCounts,
        color: AppColors.primary,
        child: StreamBuilder<ElectionModel?>(
          stream: _controller.watchElection(widget.election.id),
          initialData: widget.election,
          builder: (context, snapshot) {
            final election = snapshot.data ?? widget.election;
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.xxl),
              children: [
                ElectionStatusCard(election: election, showHiddenIcon: true),
                const SizedBox(height: AppSpacing.md),
                TurnoutCard(invited: _invitedCount, voted: _voteCount),
                const SizedBox(height: AppSpacing.md),
                if (election.isClosed || !election.hideLiveResults)
                  _Results(election: election, controller: _controller)
                else
                  const AppNoticeBanner(
                    icon: Icons.visibility_off_outlined,
                    kind: AppStatusKind.warning,
                    message:
                      'Per-candidate counts are hidden while the election is '
                      'open. This prevents strategic timing of the close. '
                      'Results unlock automatically when you close the election.',
                  ),
                const SizedBox(height: AppSpacing.xl),
                if (election.isOpen)
                  ElevatedButton.icon(
                    onPressed: _closing ? null : _onClose,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.danger,
                      foregroundColor: Colors.white,
                    ),
                    icon: _closing
                        ? const SizedBox(
                            height: 18, width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white),
                            ),
                          )
                        : const Icon(Icons.lock_outline_rounded),
                    label: const Text('Close election and freeze results'),
                  ),
                if (election.isClosed) ...[
                  const SizedBox(height: AppSpacing.sm),
                  ElevatedButton.icon(
                    onPressed: () => _onExportPdf(election),
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('Export results as PDF'),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Results extends StatelessWidget {
  final ElectionModel      election;
  final ElectionController controller;
  const _Results({required this.election, required this.controller});

  @override
  Widget build(BuildContext context) {
    if (election.isClosed && election.finalResults != null) {
      final entries = election.finalResults!.entries
          .map((e) => Map<String, dynamic>.from(e.value as Map))
          .toList()
        ..sort((a, b) =>
            (b['vote_count'] as int).compareTo(a['vote_count'] as int));
      return ResultsCard(
        title: 'Final results',
        rows: entries
            .map((e) => ResultRow(
                  name:  e['name']       as String,
                  count: e['vote_count'] as int,
                ))
            .toList(),
      );
    }
    return StreamBuilder<List<CandidateModel>>(
      stream: controller.watchCandidates(election.id),
      builder: (context, snap) {
        final candidates = (snap.data ?? const <CandidateModel>[])
          ..sort((a, b) => b.voteCount.compareTo(a.voteCount));
        return ResultsCard(
          title: 'Live results',
          rows: candidates
              .map((c) => ResultRow(name: c.name, count: c.voteCount))
              .toList(),
        );
      },
    );
  }
}
