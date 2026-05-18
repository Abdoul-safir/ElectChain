import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../controllers/election_controller.dart';
import '../models/candidate_model.dart';
import '../models/election_model.dart';

/// Read-only results view for voters.
///
/// Shown when a voter taps an election in their Invited tab and one of:
///   - they have already voted
///   - the election is closed
///   - the election is open but the organizer has set hide_live_results = false
///
/// Never shows per-candidate counts while status = 'open' AND hide_live_results.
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
      appBar: AppBar(
        title: Text(widget.election.title),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: RefreshIndicator(
        onRefresh: _refreshCounts,
        child: StreamBuilder<ElectionModel?>(
          stream: _controller.watchElection(widget.election.id),
          initialData: widget.election,
          builder: (context, snapshot) {
            final election = snapshot.data ?? widget.election;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _StatusCard(election: election),
                const SizedBox(height: 12),
                _TurnoutCard(invited: _invitedCount, voted: _voteCount),
                const SizedBox(height: 12),
                if (election.isClosed)
                  _FinalResultsCard(election: election)
                else if (!election.hideLiveResults)
                  _LiveResultsCard(election: election, controller: _controller)
                else
                  const _VotingInProgressCard(),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  final ElectionModel election;
  const _StatusCard({required this.election});

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('yyyy-MM-dd HH:mm');
    final (label, color, icon) = switch (election.status) {
      'draft'  => ('Draft',  Colors.orange, Icons.edit),
      'open'   => ('Voting in progress',  Colors.indigo, Icons.how_to_vote),
      'closed' => ('Voting closed',       Colors.grey,   Icons.lock),
      _        => (election.status, Colors.black, Icons.help_outline),
    };
    return Card(
      elevation: 0,
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    border: Border.all(color: color),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 16, color: color),
                      const SizedBox(width: 6),
                      Text(label,
                          style: TextStyle(color: color, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
            if (election.description?.isNotEmpty ?? false) ...[
              const SizedBox(height: 12),
              Text(election.description!),
            ],
            const SizedBox(height: 12),
            _kv('Opens',  fmt.format(election.startAt.toLocal())),
            _kv('Closes', fmt.format(election.endAt.toLocal())),
            if (election.closedAt != null)
              _kv('Closed at', fmt.format(election.closedAt!.toLocal())),
          ],
        ),
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          children: [
            SizedBox(width: 80, child: Text(k, style: const TextStyle(color: Colors.black54))),
            Expanded(child: Text(v, style: const TextStyle(fontWeight: FontWeight.w600))),
          ],
        ),
      );
}

class _TurnoutCard extends StatelessWidget {
  final int invited;
  final int voted;
  const _TurnoutCard({required this.invited, required this.voted});

  @override
  Widget build(BuildContext context) {
    final pct = invited == 0 ? 0.0 : (voted / invited).clamp(0.0, 1.0);
    return Card(
      elevation: 0,
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Participation',
                style: TextStyle(fontSize: 14, color: Colors.black54)),
            const SizedBox(height: 6),
            Text(
              '$voted of $invited (${(pct * 100).toStringAsFixed(1)}%)',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: pct,
                minHeight: 10,
                backgroundColor: Colors.indigo.shade50,
                valueColor: const AlwaysStoppedAnimation(Colors.indigo),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VotingInProgressCard extends StatelessWidget {
  const _VotingInProgressCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.amber.shade50,
      child: const Padding(
        padding: EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.lock_clock, color: Colors.amber),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Voting is still open. Final results will be published once the '
                'organizer closes the election. This protects the integrity of '
                'the vote by preventing strategic timing of the close.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FinalResultsCard extends StatelessWidget {
  final ElectionModel election;
  const _FinalResultsCard({required this.election});

  @override
  Widget build(BuildContext context) {
    final results = election.finalResults;
    if (results == null || results.isEmpty) {
      return Card(
        elevation: 0,
        color: Colors.white,
        child: const Padding(
          padding: EdgeInsets.all(16),
          child: Text('Final results were not recorded for this election.'),
        ),
      );
    }

    final rows = results.entries
        .map((e) => _RowData(
              name:  (e.value as Map)['name']       as String,
              count: (e.value as Map)['vote_count'] as int,
            ))
        .toList()
      ..sort((a, b) => b.count.compareTo(a.count));

    return _resultsCardBody(title: 'Final results', rows: rows);
  }
}

class _LiveResultsCard extends StatelessWidget {
  final ElectionModel      election;
  final ElectionController controller;
  const _LiveResultsCard({required this.election, required this.controller});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<CandidateModel>>(
      stream: controller.watchCandidates(election.id),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Card(
            elevation: 0,
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }
        final candidates = (snap.data ?? const <CandidateModel>[])
          ..sort((a, b) => b.voteCount.compareTo(a.voteCount));
        final rows = candidates
            .map((c) => _RowData(name: c.name, count: c.voteCount))
            .toList();
        return _resultsCardBody(title: 'Live results', rows: rows);
      },
    );
  }
}

Widget _resultsCardBody({required String title, required List<_RowData> rows}) {
  final total = rows.fold<int>(0, (a, r) => a + r.count);
  return Card(
    elevation: 0,
    color: Colors.white,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 14, color: Colors.black54)),
          const SizedBox(height: 12),
          if (rows.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('No candidates were registered for this election.'),
            )
          else
            SizedBox(
              height: 220,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  titlesData: FlTitlesData(
                    leftTitles:  const AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 28)),
                    topTitles:   const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, _) {
                          final idx = value.toInt();
                          if (idx < 0 || idx >= rows.length) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(rows[idx].name,
                                style: const TextStyle(fontSize: 11),
                                overflow: TextOverflow.ellipsis),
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
                          color: i == 0 ? Colors.green : Colors.indigo,
                          width: 24,
                          borderRadius:
                              const BorderRadius.vertical(top: Radius.circular(4)),
                        ),
                      ]),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          ...rows.asMap().entries.map((entry) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    if (entry.key == 0 && entry.value.count > 0)
                      const Padding(
                        padding: EdgeInsets.only(right: 6),
                        child: Icon(Icons.emoji_events, color: Colors.amber, size: 18),
                      ),
                    Expanded(
                      child: Text(entry.value.name,
                          style: TextStyle(
                            fontWeight: entry.key == 0
                                ? FontWeight.bold
                                : FontWeight.normal,
                          )),
                    ),
                    Text(
                      '${entry.value.count} (${total == 0 ? "0.0" : (entry.value.count / total * 100).toStringAsFixed(1)}%)',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              )),
          const Divider(),
          Row(
            children: [
              const Text('Total ballots', style: TextStyle(color: Colors.black54)),
              const Spacer(),
              Text('$total', style: const TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    ),
  );
}

class _RowData {
  final String name;
  final int    count;
  _RowData({required this.name, required this.count});
}
