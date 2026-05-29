import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../blocs/auth/auth_bloc.dart';
import '../blocs/auth/auth_event.dart';
import '../blocs/auth/auth_state.dart';
import '../cubits/election/election_cubit.dart';
import '../cubits/election/election_state.dart';
import '../cubits/organization/organization_cubit.dart';
import '../cubits/organization/organization_state.dart';
import '../models/election_model.dart';
import '../models/organization_model.dart';
import '../theme/app_theme.dart';
import '../utils/messenger.dart';
import '../widgets/widgets.dart';

class ElectChain extends StatefulWidget {
  const ElectChain({super.key});

  @override
  State<ElectChain> createState() => _ElectChainState();
}

class _ElectChainState extends State<ElectChain>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _tabs.addListener(() {
      if (_tabs.indexIsChanging) return;
      if (_tabIndex != _tabs.index) {
        setState(() => _tabIndex = _tabs.index);
      }
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _refreshAll(BuildContext context) async {
    await Future.wait([
      context.read<ElectionCubit>().refreshAll(),
      context.read<OrganizationCubit>().loadAll(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSpacing.lg,
        toolbarHeight: 64,
        title: Row(
          children: [
            Container(
              width: 32, height: 32,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: const Icon(Icons.how_to_vote_rounded,
                  color: Colors.white, size: 18),
            ),
            const SizedBox(width: AppSpacing.sm),
            const Text('VotingSystem'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () =>
                context.read<AuthBloc>().add(const AuthSignOutRequested()),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            color: AppColors.surface,
            child: TabBar(
              controller: _tabs,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textMuted,
              indicatorColor: AppColors.primary,
              indicatorWeight: 2.5,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.w700, fontSize: 13.5),
              unselectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.w600, fontSize: 13.5),
              dividerColor: AppColors.border,
              tabs: const [
                Tab(icon: Icon(Icons.how_to_vote_outlined), text: 'Vote'),
                Tab(icon: Icon(Icons.admin_panel_settings_outlined),
                    text: 'My elections'),
                Tab(icon: Icon(Icons.business_outlined), text: 'Organizations'),
              ],
            ),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () => _refreshAll(context),
        color: AppColors.primary,
        child: TabBarView(
          controller: _tabs,
          children: const [
            _InvitedTab(),
            _OwnedTab(),
            _OrganizationsTab(),
          ],
        ),
      ),
      floatingActionButton: _buildFab(),
    );
  }

  Widget? _buildFab() {
    switch (_tabIndex) {
      case 1:
        return FloatingActionButton.extended(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 1,
          icon: const Icon(Icons.add_rounded),
          label: const Text('New election'),
          onPressed: () async {
            await context.push('/elections/new');
            if (context.mounted) {
              await context.read<ElectionCubit>().refreshAll();
            }
          },
        );
      case 2:
        return FloatingActionButton.extended(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 1,
          icon: const Icon(Icons.add_rounded),
          label: const Text('New organization'),
          onPressed: () async {
            await context.push('/organizations/new');
            if (context.mounted) {
              await context.read<OrganizationCubit>().loadAll();
            }
          },
        );
      default:
        return null;
    }
  }
}

// ---------------------------------------------------------------------------
// Tab: elections the user has been invited to (voter view).
// ---------------------------------------------------------------------------

class _InvitedTab extends StatelessWidget {
  const _InvitedTab();

  @override
  Widget build(BuildContext context) {
    final authUser = context.watch<AuthBloc>().state;
    final greetingName = authUser is AuthAuthenticated
        ? authUser.user.name?.split(' ').first
        : null;

    return BlocBuilder<ElectionCubit, ElectionState>(
      builder: (context, state) {
        final all = state.invitedElections;
      return CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
              child: _Greeting(name: greetingName, isVoter: true),
            ),
          ),
          if (all.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: AppEmptyState(
                icon: Icons.inbox_outlined,
                title: 'No invitations yet',
                message:
                  'When an organizer invites you, the election will appear here.',
              ),
            )
          else ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.sm),
                child: AppSectionTitle(
                  title: 'Invited elections',
                  subtitle:
                    '${all.length} election${all.length == 1 ? '' : 's'}',
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, 96),
              sliver: SliverList.separated(
                itemCount: all.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(height: AppSpacing.md),
                itemBuilder: (context, index) {
                  final e = all[index];
                  final voted = state.hasVoted(e.id);
                  return _ElectionCard(
                    election: e,
                    badge: _voterBadge(e, voted),
                    cta: _voterCta(e, voted),
                    onTap: () => _handleVoterTap(context, e, voted),
                  );
                },
              ),
            ),
          ],
        ],
      );
      },
    );
  }

  AppStatusBadge _voterBadge(ElectionModel e, bool voted) {
    if (voted) {
      return const AppStatusBadge(
          kind: AppStatusKind.success, icon: Icons.check_rounded, label: 'Voted');
    }
    if (e.isClosed) {
      return const AppStatusBadge(
          kind: AppStatusKind.neutral, icon: Icons.lock_outline, label: 'Closed');
    }
    if (e.isOpen) {
      return const AppStatusBadge(
          kind: AppStatusKind.info, icon: Icons.bolt_rounded, label: 'Open');
    }
    return const AppStatusBadge(
        kind: AppStatusKind.warning, icon: Icons.schedule_rounded, label: 'Pending');
  }

  String _voterCta(ElectionModel e, bool voted) {
    if (voted) return 'View result';
    if (e.isClosed) return 'View result';
    if (e.isOpen) return 'Vote now';
    return 'Opens soon';
  }

  void _handleVoterTap(BuildContext context, ElectionModel e, bool voted) {
    if (voted || e.isClosed) {
      context.push('/elections/${e.id}/results', extra: e);
      return;
    }
    if (!e.isOpen) {
      showAppSnackBar(
        'Voting opens ${DateFormat('d MMM y, HH:mm').format(e.startAt.toLocal())}.',
        title: 'Not open yet',
      );
      return;
    }
    context.push('/elections/${e.id}/cast', extra: e);
  }
}

// ---------------------------------------------------------------------------
// Tab: elections the user owns (organizer view).
// ---------------------------------------------------------------------------

class _OwnedTab extends StatelessWidget {
  const _OwnedTab();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ElectionCubit, ElectionState>(
      builder: (context, state) {
        final all = state.myElections;
      return CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
              child: _Greeting(name: null, isVoter: false),
            ),
          ),
          if (all.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: AppEmptyState(
                icon: Icons.add_box_outlined,
                title: 'No elections yet',
                message:
                  'Tap "New election" below to set up your first ballot.',
              ),
            )
          else ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.sm),
                child: AppSectionTitle(
                  title: 'My elections',
                  subtitle:
                    '${all.length} election${all.length == 1 ? '' : 's'}',
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, 96),
              sliver: SliverList.separated(
                itemCount: all.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(height: AppSpacing.md),
                itemBuilder: (context, index) {
                  final e = all[index];
                  return _ElectionCard(
                    election: e,
                    badge: _ownerBadge(e),
                    cta: _ownerCta(e),
                    onTap: () => _handleOwnerTap(context, e),
                  );
                },
              ),
            ),
          ],
        ],
      );
      },
    );
  }

  AppStatusBadge _ownerBadge(ElectionModel e) {
    if (e.isDraft) {
      return const AppStatusBadge(
          kind: AppStatusKind.warning, icon: Icons.edit_outlined, label: 'Draft');
    }
    if (e.isOpen) {
      return const AppStatusBadge(
          kind: AppStatusKind.info, icon: Icons.bolt_rounded, label: 'Open');
    }
    return const AppStatusBadge(
        kind: AppStatusKind.neutral, icon: Icons.lock_outline, label: 'Closed');
  }

  String _ownerCta(ElectionModel e) {
    if (e.isDraft) return 'Continue setup';
    if (e.isOpen)  return 'Open dashboard';
    return            'View results';
  }

  void _handleOwnerTap(BuildContext context, ElectionModel e) {
    if (e.isDraft) {
      context.push('/elections/${e.id}/setup', extra: e);
    } else {
      context.push('/elections/${e.id}/dashboard', extra: e);
    }
  }
}

// ---------------------------------------------------------------------------
// Shared widgets
// ---------------------------------------------------------------------------

class _Greeting extends StatelessWidget {
  final String? name;
  final bool    isVoter;
  final bool    isOrgsTab;
  const _Greeting({
    required this.name,
    required this.isVoter,
    this.isOrgsTab = false,
  });

  @override
  Widget build(BuildContext context) {
    final greeting = name == null ? 'Welcome back' : 'Welcome back, $name';
    final subtitle = isOrgsTab
        ? 'Members of an organization are automatically eligible for every election it hosts.'
        : isVoter
            ? 'Cast your ballot in elections you are invited to.'
            : 'Manage your elections, candidates, and voters.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          greeting,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: const TextStyle(
            fontSize: 13.5,
            color: AppColors.textMuted,
          ),
        ),
      ],
    );
  }
}

class _ElectionCard extends StatelessWidget {
  final ElectionModel  election;
  final AppStatusBadge badge;
  final String         cta;
  final VoidCallback   onTap;

  const _ElectionCard({
    required this.election,
    required this.badge,
    required this.cta,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('d MMM y, HH:mm');
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  election.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              badge,
            ],
          ),
          if (election.description?.isNotEmpty ?? false) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              election.description!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textMuted,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              const Icon(Icons.event_outlined,
                  size: 14, color: AppColors.textMuted),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  '${fmt.format(election.startAt.toLocal())}  →  '
                  '${fmt.format(election.endAt.toLocal())}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Row(
                children: [
                  Text(
                    cta,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(Icons.arrow_forward_rounded,
                      size: 14, color: AppColors.primary),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tab: organizations the user belongs to.
// ---------------------------------------------------------------------------

class _OrganizationsTab extends StatelessWidget {
  const _OrganizationsTab();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<OrganizationCubit, OrganizationState>(
      builder: (context, state) {
        final all = state.organizations;
        if (state.loading && all.isEmpty) {
        return const Center(child: CircularProgressIndicator());
      }
      return CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
              child: _Greeting(name: null, isVoter: false, isOrgsTab: true),
            ),
          ),
          if (all.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: AppEmptyState(
                icon: Icons.business_outlined,
                title: 'No organizations yet',
                message:
                  'Tap "New organization" below. Members are automatically '
                  'eligible to vote in every election it hosts.',
              ),
            )
          else ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.sm),
                child: AppSectionTitle(
                  title: 'My organizations',
                  subtitle:
                    '${all.length} organization${all.length == 1 ? '' : 's'}',
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, 96),
              sliver: SliverList.separated(
                itemCount: all.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(height: AppSpacing.md),
                itemBuilder: (context, i) => _OrganizationCard(org: all[i]),
              ),
            ),
          ],
        ],
      );
      },
    );
  }
}

class _OrganizationCard extends StatelessWidget {
  final OrganizationModel org;
  const _OrganizationCard({required this.org});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: () => context.push('/organizations/${org.id}'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: [
          Container(
            width: 44, height: 44,
            decoration: BoxDecoration(
              color: AppColors.primarySurface,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: const Icon(Icons.business_rounded,
                color: AppColors.primary, size: 22),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  org.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    const Icon(Icons.group_outlined,
                        size: 12, color: AppColors.textMuted),
                    const SizedBox(width: 3),
                    Text(
                      '${org.memberCount ?? '–'} member'
                      '${org.memberCount == 1 ? '' : 's'}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          AppStatusBadge(
            kind: org.amAdmin ? AppStatusKind.info : AppStatusKind.neutral,
            icon: org.amAdmin
                ? Icons.shield_outlined : Icons.person_outline_rounded,
            label: org.myRole?.label ?? 'Member',
          ),
          const SizedBox(width: AppSpacing.xs),
          const Icon(Icons.arrow_forward_ios_rounded,
              size: 14, color: AppColors.textMuted),
        ],
      ),
    );
  }
}
