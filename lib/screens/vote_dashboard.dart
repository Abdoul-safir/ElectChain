import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import '../cubits/election/election_cubit.dart';
import '../models/candidate_model.dart';
import '../models/election_model.dart';
import '../services/pdf_export_service.dart';
import '../theme/app_theme.dart';
import '../utils/messenger.dart';
import '../widgets/widgets.dart';

class VoteDashboard extends StatefulWidget {
  final ElectionModel election;

  const VoteDashboard({super.key, required this.election});

  @override
  State<VoteDashboard> createState() => _VoteDashboardState();
}

class _VoteDashboardState extends State<VoteDashboard> {
  int _invitedCount = 0;
  int _voteCount = 0;
  bool _closing = false;

  ElectionCubit get _cubit => context.read<ElectionCubit>();

  @override
  void initState() {
    super.initState();
    _refreshCounts();
  }

  Future<void> _refreshCounts() async {
    final results = await Future.wait([
      _cubit.countInvitedVoters(widget.election.id),
      _cubit.countVotes(widget.election.id),
    ]);
    if (!mounted) return;
    setState(() {
      _invitedCount = results[0];
      _voteCount = results[1];
    });
  }

  Future<void> _onExportPdf(ElectionModel election) async {
    try {
      await Printing.layoutPdf(
        name: 'election-${election.title}-results.pdf',
        onLayout: (_) => PdfExportService.instance.buildElectionResults(
          election: election,
          invitedCount: _invitedCount,
        ),
      );
    } catch (e) {
      showAppSnackBar(e.toString(), title: 'Export failed');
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
    final result = await _cubit.closeElection(widget.election.id);
    if (mounted) setState(() => _closing = false);
    if (result != null && mounted) {
      showAppSnackBar(
        'Final tally frozen at ${result['total_votes']} vote(s).',
        title: 'Election closed',
      );
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Dashboard',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
            Text(
              widget.election.title,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Manage voters',
            icon: const Icon(Icons.people_outline_rounded),
            onPressed: () {
              context
                  .push(
                    '/elections/${widget.election.id}/voters',
                    extra: widget.election,
                  )
                  .then((_) => _refreshCounts());
            },
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshCounts,
        color: AppColors.primary,
        child: StreamBuilder<ElectionModel?>(
          stream: _cubit.watchElection(widget.election.id),
          initialData: widget.election,
          builder: (context, snapshot) {
            final election = snapshot.data ?? widget.election;
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                ElectionStatusCard(election: election, showHiddenIcon: true),
                const SizedBox(height: AppSpacing.md),
                TurnoutCard(invited: _invitedCount, voted: _voteCount),
                const SizedBox(height: AppSpacing.md),
                if (election.isClosed || !election.hideLiveResults)
                  _DashboardResults(election: election, cubit: _cubit)
                else
                  const ResultsHiddenCard(),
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
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          )
                        : const Icon(Icons.lock_outline_rounded),
                    label: const Text('Close election and freeze results'),
                  ),
                if (election.isClosed) ...[
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton.icon(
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

class _DashboardResults extends StatelessWidget {
  final ElectionModel election;
  final ElectionCubit cubit;

  const _DashboardResults({
    required this.election,
    required this.cubit,
  });

  @override
  Widget build(BuildContext context) {
    if (election.isClosed && election.finalResults != null) {
      final entries = election.finalResults!.entries
          .map(
            (e) => ElectionResultEntry(
              name: (e.value as Map)['name'] as String,
              count: (e.value as Map)['vote_count'] as int,
            ),
          )
          .toList();
      return ElectionResultsPanel(
        title: 'Final results',
        entries: entries,
        isFinal: true,
      );
    }

    return StreamBuilder<List<CandidateModel>>(
      stream: cubit.watchCandidates(election.id),
      builder: (context, snap) {
        final candidates = snap.data ?? const <CandidateModel>[];
        final entries = candidates
            .map(
              (c) => ElectionResultEntry(
                name: c.name,
                count: c.voteCount,
                avatarUrl: c.avatarUrl,
              ),
            )
            .toList();
        return ElectionResultsPanel(
          title: 'Live results',
          entries: entries,
          isLive: !election.isClosed,
          isFinal: election.isClosed,
        );
      },
    );
  }
}
