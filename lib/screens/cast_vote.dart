import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../controllers/election_controller.dart';
import '../models/candidate_model.dart';
import '../models/election_model.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';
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
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56, height: 56,
                  decoration: BoxDecoration(
                    color: AppColors.warningSurface,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                  ),
                  child: const Icon(Icons.priority_high_rounded,
                      size: 30, color: AppColors.warning),
                ),
                const SizedBox(height: AppSpacing.lg),
                const Text(
                  'Confirm your vote',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                const Text(
                  'This action cannot be undone.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 14),
                ),
                const SizedBox(height: AppSpacing.lg),
                _CandidatePreview(candidate: candidate),
                const SizedBox(height: AppSpacing.xl),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => Navigator.of(ctx).pop(true),
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: const Text('Confirm'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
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
      'outside_window'    => ('Voting closed',     'Voting is not currently open.'),
      'election_not_open' => ('Not open yet',      'The organizer has not opened this election yet.'),
      'election_not_found'=> ('Election not found','That election no longer exists.'),
      'candidate_invalid' => ('Invalid candidate', 'That candidate is not part of this election.'),
      'unauthenticated'   => ('Please sign in',    'Your session expired. Sign in again.'),
      _                   => ('Could not cast vote', code),
    };
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('d MMM y, HH:mm');
    final windowText =
        '${dateFmt.format(widget.election.startAt.toLocal())} → '
        '${dateFmt.format(widget.election.endAt.toLocal())}';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cast your vote'),
      ),
      body: StreamBuilder<List<CandidateModel>>(
        stream: _controller.watchCandidates(widget.election.id),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final candidates = snapshot.data ?? const <CandidateModel>[];
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
                  child: _ElectionHeader(
                    election: widget.election,
                    windowText: windowText,
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
                  child: AppSectionTitle(
                    title: 'Choose a candidate',
                    subtitle: candidates.isEmpty
                        ? 'No candidates yet'
                        : '${candidates.length} option${candidates.length == 1 ? '' : 's'}',
                  ),
                ),
              ),
              if (candidates.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: AppEmptyState(
                    icon: Icons.how_to_vote_outlined,
                    title: 'No candidates yet',
                    message: 'The organizer has not added candidates to this election.',
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, 120),
                  sliver: SliverList.separated(
                    itemCount: candidates.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.md),
                    itemBuilder: (context, index) {
                      final c = candidates[index];
                      final isSelected = _selected?.id == c.id;
                      return _CandidateTile(
                        candidate: c,
                        selected: isSelected,
                        onTap: _submitting
                            ? null
                            : () => setState(() => _selected = c),
                      );
                    },
                  ),
                ),
            ],
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.lg),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: ElevatedButton.icon(
            onPressed: (_selected == null || _submitting)
                ? null
                : () => _confirmAndCast(_selected!),
            icon: _submitting
                ? const SizedBox(
                    height: 18, width: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Icon(Icons.how_to_vote_rounded),
            label: Text(
              _submitting
                  ? 'Casting…'
                  : _selected == null
                      ? 'Select a candidate to continue'
                      : 'Cast vote for ${_selected!.name}',
            ),
          ),
        ),
      ),
    );
  }
}

class _ElectionHeader extends StatelessWidget {
  final ElectionModel election;
  final String windowText;

  const _ElectionHeader({required this.election, required this.windowText});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  election.title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    height: 1.25,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              const AppStatusBadge(
                kind: AppStatusKind.info,
                icon: Icons.lock_clock_outlined,
                label: 'Open',
              ),
            ],
          ),
          if (election.description?.isNotEmpty ?? false) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              election.description!,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              const Icon(Icons.event_outlined,
                  size: 16, color: AppColors.textMuted),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  windowText,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CandidateTile extends StatelessWidget {
  final CandidateModel candidate;
  final bool selected;
  final VoidCallback? onTap;

  const _CandidateTile({
    required this.candidate,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      color: selected ? AppColors.primarySurface : AppColors.surface,
      borderSide: BorderSide(
        color: selected ? AppColors.primary : AppColors.border,
        width: selected ? 1.5 : 1,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      child: Row(
        children: [
          _Avatar(url: candidate.avatarUrl, selected: selected),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  candidate.name,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? AppColors.primary : AppColors.textPrimary,
                  ),
                ),
                if (candidate.description?.isNotEmpty ?? false) ...[
                  const SizedBox(height: 2),
                  Text(
                    candidate.description!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textMuted,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          _RadioIndicator(selected: selected),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  final String? url;
  final bool selected;
  const _Avatar({required this.url, required this.selected});

  @override
  Widget build(BuildContext context) {
    final hasUrl = url?.isNotEmpty ?? false;
    return Container(
      width: 44, height: 44,
      decoration: BoxDecoration(
        color: selected ? AppColors.surface : AppColors.primarySurface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        image: hasUrl
            ? DecorationImage(image: NetworkImage(url!), fit: BoxFit.cover)
            : null,
        border: Border.all(
          color: selected ? AppColors.primary : Colors.transparent,
        ),
      ),
      child: hasUrl
          ? null
          : const Icon(Icons.person_outline_rounded,
              color: AppColors.primary, size: 22),
    );
  }
}

class _RadioIndicator extends StatelessWidget {
  final bool selected;
  const _RadioIndicator({required this.selected});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      width: 22, height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? AppColors.primary : Colors.transparent,
        border: Border.all(
          color: selected ? AppColors.primary : AppColors.borderStrong,
          width: 2,
        ),
      ),
      child: selected
          ? const Icon(Icons.check_rounded, color: Colors.white, size: 14)
          : null,
    );
  }
}

class _CandidatePreview extends StatelessWidget {
  final CandidateModel candidate;
  const _CandidatePreview({required this.candidate});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.primarySurface,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          _Avatar(url: candidate.avatarUrl, selected: true),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  candidate.name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (candidate.description?.isNotEmpty ?? false) ...[
                  const SizedBox(height: 2),
                  Text(
                    candidate.description!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
