import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';

import '../controllers/election_controller.dart';
import '../models/candidate_model.dart';
import '../models/election_model.dart';
import '../services/pdf_export_service.dart';
import 'voter_management.dart';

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
    final confirm = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Close this election?'),
        content: const Text(
          'Closing freezes the current vote counts as the final result. '
          'No further votes can be cast. This cannot be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Get.back(result: true),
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
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Manage voters',
            icon: const Icon(Icons.people),
            onPressed: () {
              Get.to(() => VoterManagement(election: widget.election))
                  ?.then((_) => _refreshCounts());
            },
          ),
        ],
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
                if (election.isClosed || !election.hideLiveResults)
                  _ResultsCard(election: election, controller: _controller)
                else
                  const _HiddenResultsCard(),
                const SizedBox(height: 24),
                if (election.isOpen)
                  SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: _closing ? null : _onClose,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                      ),
                      icon: _closing
                          ? const SizedBox(
                              height: 16, width: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.lock),
                      label: const Text('Close election and freeze results'),
                    ),
                  ),
                if (election.isClosed) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: () => _onExportPdf(election),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.indigo,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.picture_as_pdf),
                      label: const Text('Export results as PDF'),
                    ),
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

class _StatusCard extends StatelessWidget {
  final ElectionModel election;
  const _StatusCard({required this.election});

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('yyyy-MM-dd HH:mm');
    final (label, color) = switch (election.status) {
      'draft'  => ('Draft',  Colors.orange),
      'open'   => ('Open',   Colors.indigo),
      'closed' => ('Closed', Colors.grey),
      _        => (election.status, Colors.black),
    };
    return Card(
      elevation: 0,
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  border: Border.all(color: color),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(label,
                    style: TextStyle(color: color, fontWeight: FontWeight.bold)),
              ),
              const Spacer(),
              if (election.hideLiveResults && !election.isClosed)
                const Tooltip(
                  message: 'Results hidden until election closes',
                  child: Icon(Icons.visibility_off, color: Colors.black54),
                ),
            ]),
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
            const Text('Turnout', style: TextStyle(fontSize: 14, color: Colors.black54)),
            const SizedBox(height: 6),
            Text(
              '$voted of $invited (${(pct * 100).toStringAsFixed(1)}%)',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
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

class _HiddenResultsCard extends StatelessWidget {
  const _HiddenResultsCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.amber.shade50,
      child: const Padding(
        padding: EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.visibility_off, color: Colors.amber),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Per-candidate counts are hidden while the election is open. '
                'This prevents the organizer from strategically timing the close. '
                'Results unlock automatically when you close the election.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultsCard extends StatelessWidget {
  final ElectionModel      election;
  final ElectionController controller;
  const _ResultsCard({required this.election, required this.controller});

  @override
  Widget build(BuildContext context) {
    if (election.isClosed && election.finalResults != null) {
      final entries = election.finalResults!.entries
          .map((e) => Map<String, dynamic>.from(e.value as Map))
          .toList()
        ..sort((a, b) => (b['vote_count'] as int).compareTo(a['vote_count'] as int));
      return _buildCard(
        title: 'Final results',
        rows: entries
            .map((e) => _Row(name: e['name'] as String, count: e['vote_count'] as int))
            .toList(),
      );
    }

    return StreamBuilder<List<CandidateModel>>(
      stream: controller.watchCandidates(election.id),
      builder: (context, snap) {
        final candidates = (snap.data ?? const <CandidateModel>[])
          ..sort((a, b) => b.voteCount.compareTo(a.voteCount));
        return _buildCard(
          title: 'Live results',
          rows: candidates.map((c) => _Row(name: c.name, count: c.voteCount)).toList(),
        );
      },
    );
  }

  Widget _buildCard({required String title, required List<_Row> rows}) {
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
                child: Text('No candidates yet.'),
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
                            color: Colors.indigo,
                            width: 24,
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                          ),
                        ]),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            ...rows.map((r) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Expanded(child: Text(r.name)),
                      Text(
                        '${r.count} (${total == 0 ? "0.0" : (r.count / total * 100).toStringAsFixed(1)}%)',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                )),
            const Divider(),
            Row(
              children: [
                const Text('Total votes', style: TextStyle(color: Colors.black54)),
                const Spacer(),
                Text('$total', style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Row {
  final String name;
  final int    count;
  _Row({required this.name, required this.count});
}
