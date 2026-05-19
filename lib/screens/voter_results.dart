import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../controllers/election_controller.dart';
import '../models/candidate_model.dart';
import '../models/election_model.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';

class VoterResults extends StatefulWidget {
  final ElectionModel election;

  const VoterResults({super.key, required this.election});

  @override
  State<VoterResults> createState() => _VoterResultsState();
}

class _VoterResultsState extends State<VoterResults> {
  late final ElectionController _controller;
  int _invitedCount = 0;
  int _voteCount    = 0;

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.election.title)),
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
                ElectionStatusCard(election: election),
                const SizedBox(height: AppSpacing.md),
                TurnoutCard(invited: _invitedCount, voted: _voteCount),
                const SizedBox(height: AppSpacing.md),
                if (election.isClosed)
                  _FinalResults(election: election)
                else if (!election.hideLiveResults)
                  _LiveResults(election: election, controller: _controller)
                else
                  const AppNoticeBanner(
                    icon: Icons.lock_clock_rounded,
                    kind: AppStatusKind.warning,
                    message:
                      'Voting is still open. Final results will be published '
                      'once the organizer closes the election. This protects '
                      'the integrity of the vote by preventing strategic '
                      'timing of the close.',
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _FinalResults extends StatelessWidget {
  final ElectionModel election;
  const _FinalResults({required this.election});

  @override
  Widget build(BuildContext context) {
    final results = election.finalResults;
    if (results == null || results.isEmpty) {
      return const AppCard(
        child: Text('Final results were not recorded for this election.',
            style: TextStyle(color: AppColors.textBody)),
      );
    }
    final rows = results.entries
        .map((e) => ResultRow(
              name:  (e.value as Map)['name']       as String,
              count: (e.value as Map)['vote_count'] as int,
            ))
        .toList()
      ..sort((a, b) => b.count.compareTo(a.count));
    return ResultsCard(title: 'Final results', rows: rows);
  }
}

class _LiveResults extends StatelessWidget {
  final ElectionModel      election;
  final ElectionController controller;
  const _LiveResults({required this.election, required this.controller});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<CandidateModel>>(
      stream: controller.watchCandidates(election.id),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const AppCard(
            child: Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }
        final candidates = (snap.data ?? const <CandidateModel>[])
          ..sort((a, b) => b.voteCount.compareTo(a.voteCount));
        final rows = candidates
            .map((c) => ResultRow(name: c.name, count: c.voteCount))
            .toList();
        return ResultsCard(title: 'Live results', rows: rows);
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Shared widgets used by both VoterResults and VoteDashboard.
// ---------------------------------------------------------------------------

class ElectionStatusCard extends StatelessWidget {
  final ElectionModel election;
  final bool showHiddenIcon;

  const ElectionStatusCard({
    super.key,
    required this.election,
    this.showHiddenIcon = false,
  });

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('d MMM y, HH:mm');
    final badge = switch (election.status) {
      'draft'  => const AppStatusBadge(
          kind: AppStatusKind.warning,
          icon: Icons.edit_outlined, label: 'Draft'),
      'open'   => const AppStatusBadge(
          kind: AppStatusKind.info,
          icon: Icons.bolt_rounded, label: 'Voting open'),
      'closed' => const AppStatusBadge(
          kind: AppStatusKind.neutral,
          icon: Icons.lock_outline_rounded, label: 'Voting closed'),
      _ => AppStatusBadge(label: election.status),
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              badge,
              const Spacer(),
              if (showHiddenIcon
                  && election.hideLiveResults
                  && !election.isClosed)
                const Tooltip(
                  message: 'Results hidden until close',
                  child: Icon(Icons.visibility_off_outlined,
                      color: AppColors.textMuted, size: 18),
                ),
            ],
          ),
          if (election.description?.isNotEmpty ?? false) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              election.description!,
              style: const TextStyle(
                color: AppColors.textBody, fontSize: 13.5, height: 1.4),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          const Divider(),
          AppInfoRow(label: 'Opens',  value: fmt.format(election.startAt.toLocal())),
          AppInfoRow(label: 'Closes', value: fmt.format(election.endAt.toLocal())),
          if (election.closedAt != null)
            AppInfoRow(
              label: 'Closed at',
              value: fmt.format(election.closedAt!.toLocal()),
            ),
        ],
      ),
    );
  }
}

class TurnoutCard extends StatelessWidget {
  final int invited;
  final int voted;
  const TurnoutCard({super.key, required this.invited, required this.voted});

  @override
  Widget build(BuildContext context) {
    final pct = invited == 0 ? 0.0 : (voted / invited).clamp(0.0, 1.0);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'PARTICIPATION',
            style: TextStyle(
              fontSize: 11, color: AppColors.textMuted,
              fontWeight: FontWeight.w700, letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$voted',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.5,
                  height: 1.0,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'of $invited',
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              Text(
                '${(pct * 100).toStringAsFixed(1)}%',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 8,
              backgroundColor: AppColors.primarySurface,
              valueColor: const AlwaysStoppedAnimation(AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }
}

class ResultRow {
  final String name;
  final int    count;
  const ResultRow({required this.name, required this.count});
}

class ResultsCard extends StatelessWidget {
  final String title;
  final List<ResultRow> rows;

  const ResultsCard({super.key, required this.title, required this.rows});

  @override
  Widget build(BuildContext context) {
    final total = rows.fold<int>(0, (a, r) => a + r.count);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title.toUpperCase(),
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              Text(
                '$total ballot${total == 1 ? '' : 's'}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (rows.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: Text(
                'No candidates were registered for this election.',
                style: TextStyle(color: AppColors.textMuted),
              ),
            )
          else ...[
            SizedBox(height: 200, child: _Chart(rows: rows)),
            const SizedBox(height: AppSpacing.lg),
            const Divider(),
            const SizedBox(height: AppSpacing.xs),
            ...rows.asMap().entries.map((entry) {
              final i = entry.key;
              final r = entry.value;
              final pct = total == 0 ? 0.0 : (r.count / total) * 100;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Row(
                  children: [
                    SizedBox(
                      width: 24,
                      child: i == 0 && r.count > 0
                          ? const Icon(Icons.emoji_events_rounded,
                              color: AppColors.warning, size: 18)
                          : Text(
                              '${i + 1}.',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                    Expanded(
                      child: Text(
                        r.name,
                        style: TextStyle(
                          fontWeight: i == 0
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      '${r.count}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    SizedBox(
                      width: 56,
                      child: Text(
                        '${pct.toStringAsFixed(1)}%',
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}

class _Chart extends StatelessWidget {
  final List<ResultRow> rows;
  const _Chart({required this.rows});

  @override
  Widget build(BuildContext context) {
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        gridData: const FlGridData(
          show: true,
          drawVerticalLine: false,
        ),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
            ),
          ),
          topTitles:   const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              getTitlesWidget: (value, _) {
                final idx = value.toInt();
                if (idx < 0 || idx >= rows.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    rows[idx].name,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              },
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        barGroups: [
          for (var i = 0; i < rows.length; i++)
            BarChartGroupData(x: i, barRods: [
              BarChartRodData(
                toY: rows[i].count.toDouble(),
                color: i == 0 ? AppColors.success : AppColors.primary,
                width: 28,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadius.sm),
                ),
              ),
            ]),
        ],
      ),
    );
  }
}
