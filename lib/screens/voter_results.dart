import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubits/election/election_cubit.dart';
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
  int _invitedCount = 0;
  int _voteCount = 0;

  @override
  void initState() {
    super.initState();
    _refreshCounts();
  }

  Future<void> _refreshCounts() async {
    final cubit = context.read<ElectionCubit>();
    final results = await Future.wait([
      cubit.countInvitedVoters(widget.election.id),
      cubit.countVotes(widget.election.id),
    ]);
    if (!mounted) return;
    setState(() {
      _invitedCount = results[0];
      _voteCount = results[1];
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Results',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
            Text(
              widget.election.title,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _refreshCounts,
        color: AppColors.primary,
        child: StreamBuilder<ElectionModel?>(
          stream: context.read<ElectionCubit>().watchElection(widget.election.id),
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
                ElectionStatusCard(election: election),
                const SizedBox(height: AppSpacing.md),
                TurnoutCard(invited: _invitedCount, voted: _voteCount),
                const SizedBox(height: AppSpacing.md),
                if (election.isClosed)
                  _FinalResults(election: election)
                else if (!election.hideLiveResults)
                  _LiveResults(
                    election: election,
                    cubit: context.read<ElectionCubit>(),
                  )
                else
                  const ResultsHiddenCard(),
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
        child: Text(
          'Final results were not recorded for this election.',
          style: TextStyle(color: AppColors.textBody),
        ),
      );
    }
    final entries = results.entries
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
}

class _LiveResults extends StatelessWidget {
  final ElectionModel election;
  final ElectionCubit cubit;
  const _LiveResults({required this.election, required this.cubit});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<CandidateModel>>(
      stream: cubit.watchCandidates(election.id),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const AppCard(
            child: Padding(
              padding: EdgeInsets.all(AppSpacing.xl),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }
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
          isLive: true,
        );
      },
    );
  }
}
