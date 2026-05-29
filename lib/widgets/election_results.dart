import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/election_model.dart';
import '../theme/app_theme.dart';
import 'app_widgets.dart';

/// One candidate line in a results breakdown.
class ElectionResultEntry {
  final String name;
  final int count;
  final String? avatarUrl;

  const ElectionResultEntry({
    required this.name,
    required this.count,
    this.avatarUrl,
  });
}

// ---------------------------------------------------------------------------
// Status & turnout (shared by voter + organizer views)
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
      'draft' => const AppStatusBadge(
          kind: AppStatusKind.warning,
          icon: Icons.edit_outlined,
          label: 'Draft',
        ),
      'open' => const AppStatusBadge(
          kind: AppStatusKind.info,
          icon: Icons.bolt_rounded,
          label: 'Voting open',
        ),
      'closed' => const AppStatusBadge(
          kind: AppStatusKind.neutral,
          icon: Icons.lock_outline_rounded,
          label: 'Voting closed',
        ),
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
              if (showHiddenIcon && election.hideLiveResults && !election.isClosed)
                const Tooltip(
                  message: 'Results hidden until close',
                  child: Icon(
                    Icons.visibility_off_outlined,
                    color: AppColors.textMuted,
                    size: 18,
                  ),
                ),
            ],
          ),
          if (election.description?.isNotEmpty ?? false) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              election.description!,
              style: const TextStyle(
                color: AppColors.textBody,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          const Divider(),
          AppInfoRow(label: 'Opens', value: fmt.format(election.startAt.toLocal())),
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
    final pctLabel = '${(pct * 100).toStringAsFixed(1)}%';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.primarySurface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: const Icon(
                  Icons.how_to_vote_rounded,
                  color: AppColors.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Participation',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'Ballots cast vs invited voters',
                      style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              Text(
                pctLabel,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$voted',
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  height: 1,
                  letterSpacing: -1,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 6, bottom: 4),
                child: Text(
                  'of $invited invited',
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 10,
              backgroundColor: AppColors.primarySurface,
              valueColor: const AlwaysStoppedAnimation(AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Results panel
// ---------------------------------------------------------------------------

class ElectionResultsPanel extends StatelessWidget {
  final String title;
  final List<ElectionResultEntry> entries;
  final bool isLive;
  final bool isFinal;

  const ElectionResultsPanel({
    super.key,
    required this.title,
    required this.entries,
    this.isLive = false,
    this.isFinal = false,
  });

  int get _total => entries.fold(0, (sum, e) => sum + e.count);

  List<ElectionResultEntry> get _sorted {
    final copy = List<ElectionResultEntry>.from(entries)
      ..sort((a, b) => b.count.compareTo(a.count));
    return copy;
  }

  @override
  Widget build(BuildContext context) {
    final sorted = _sorted;
    final leader = sorted.isNotEmpty && sorted.first.count > 0 ? sorted.first : null;
    final maxCount = leader?.count ?? 0;

    return AppCard(
      elevated: isFinal,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ResultsHeader(
            title: title,
            total: _total,
            isLive: isLive,
            isFinal: isFinal,
          ),
          if (sorted.isEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            const _ResultsEmptyState(),
          ] else ...[
            if (leader != null && isFinal) ...[
              const SizedBox(height: AppSpacing.lg),
              _WinnerBanner(leader: leader, total: _total),
            ],
            const SizedBox(height: AppSpacing.lg),
            ...sorted.asMap().entries.map((entry) {
              final index = entry.key;
              final row = entry.value;
              final share = _total == 0 ? 0.0 : row.count / _total;
              final barScale = maxCount == 0 ? 0.0 : row.count / maxCount;
              return Padding(
                padding: EdgeInsets.only(
                  bottom: index < sorted.length - 1 ? AppSpacing.md : 0,
                ),
                child: _ResultRowTile(
                  rank: index + 1,
                  entry: row,
                  share: share,
                  barScale: barScale,
                  isLeader: index == 0 && row.count > 0,
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}

class _ResultsHeader extends StatelessWidget {
  final String title;
  final int total;
  final bool isLive;
  final bool isFinal;

  const _ResultsHeader({
    required this.title,
    required this.total,
    required this.isLive,
    required this.isFinal,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$total ballot${total == 1 ? '' : 's'} counted',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        if (isLive)
          const _LiveBadge()
        else if (isFinal)
          const AppStatusBadge(
            kind: AppStatusKind.success,
            icon: Icons.verified_outlined,
            label: 'Certified',
          ),
      ],
    );
  }
}

class _LiveBadge extends StatelessWidget {
  const _LiveBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.infoSurface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.info.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: AppColors.info,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          const Text(
            'Live',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.info,
            ),
          ),
        ],
      ),
    );
  }
}

class _WinnerBanner extends StatelessWidget {
  final ElectionResultEntry leader;
  final int total;

  const _WinnerBanner({required this.leader, required this.total});

  @override
  Widget build(BuildContext context) {
    final pct = total == 0 ? 0.0 : (leader.count / total) * 100;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            AppColors.successSurface,
            AppColors.primarySurface,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: const Icon(
              Icons.emoji_events_rounded,
              color: AppColors.warning,
              size: 28,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Leading',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                    color: AppColors.success,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  leader.name,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
                Text(
                  '${leader.count} vote${leader.count == 1 ? '' : 's'} · '
                  '${pct.toStringAsFixed(1)}% of ballots',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultRowTile extends StatelessWidget {
  final int rank;
  final ElectionResultEntry entry;
  final double share;
  final double barScale;
  final bool isLeader;

  const _ResultRowTile({
    required this.rank,
    required this.entry,
    required this.share,
    required this.barScale,
    required this.isLeader,
  });

  @override
  Widget build(BuildContext context) {
    final barColor = isLeader ? AppColors.success : AppColors.primary;
    final pctLabel = '${(share * 100).toStringAsFixed(1)}%';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _RankBadge(rank: rank, isLeader: isLeader),
        const SizedBox(width: AppSpacing.sm),
        _CandidateAvatar(name: entry.name, url: entry.avatarUrl, highlighted: isLeader),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      entry.name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: isLeader ? FontWeight.w700 : FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    '${entry.count}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: isLeader ? AppColors.success : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 4),
                  SizedBox(
                    width: 48,
                    child: Text(
                      pctLabel,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              TweenAnimationBuilder<double>(
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                tween: Tween(begin: 0, end: barScale),
                builder: (context, value, _) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: LinearProgressIndicator(
                      value: value,
                      minHeight: 8,
                      backgroundColor: AppColors.surfaceMuted,
                      valueColor: AlwaysStoppedAnimation(
                        barColor.withValues(alpha: isLeader ? 1 : 0.75),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RankBadge extends StatelessWidget {
  final int rank;
  final bool isLeader;

  const _RankBadge({required this.rank, required this.isLeader});

  @override
  Widget build(BuildContext context) {
    if (isLeader) {
      return const SizedBox(
        width: 28,
        child: Icon(Icons.emoji_events_rounded, color: AppColors.warning, size: 22),
      );
    }
    return SizedBox(
      width: 28,
      child: Text(
        '$rank',
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: AppColors.textMuted,
        ),
      ),
    );
  }
}

class _CandidateAvatar extends StatelessWidget {
  final String name;
  final String? url;
  final bool highlighted;

  const _CandidateAvatar({
    required this.name,
    required this.url,
    required this.highlighted,
  });

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final borderColor =
        highlighted ? AppColors.success : AppColors.border;
    final hasUrl = url != null && url!.isNotEmpty;

    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: highlighted ? 2 : 1),
        color: AppColors.primarySurface,
      ),
      clipBehavior: Clip.antiAlias,
      child: hasUrl
          ? Image.network(
              url!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Center(
                child: Text(
                  _initials,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: highlighted ? AppColors.success : AppColors.primary,
                  ),
                ),
              ),
            )
          : Center(
              child: Text(
                _initials,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: highlighted ? AppColors.success : AppColors.primary,
                ),
              ),
            ),
    );
  }
}

class _ResultsEmptyState extends StatelessWidget {
  const _ResultsEmptyState();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: const Icon(
            Icons.bar_chart_rounded,
            size: 28,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const Text(
          'No votes recorded yet',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        const Text(
          'Counts will appear here as ballots are cast.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: AppColors.textMuted, height: 1.4),
        ),
      ],
    );
  }
}

/// Shown when live results are withheld until the election closes.
class ResultsHiddenCard extends StatelessWidget {
  const ResultsHiddenCard({super.key});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: AppColors.warningSurface,
      borderSide: BorderSide(color: AppColors.warning.withValues(alpha: 0.35)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: const Icon(Icons.lock_clock_rounded, color: AppColors.warning),
          ),
          const SizedBox(width: AppSpacing.md),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Results not published yet',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: AppSpacing.xs),
                Text(
                  'The organizer is hiding live counts while voting is open. '
                  'Final rankings will appear here once the election closes.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textBody,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

typedef ResultRow = ElectionResultEntry;
