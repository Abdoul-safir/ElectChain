import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../controllers/auth_controller.dart';
import '../controllers/election_controller.dart';
import '../models/election_model.dart';
import 'add_candidate.dart';
import 'cast_vote.dart';
import 'create_vote.dart';
import 'vote_dashboard.dart';

class ElectChain extends StatefulWidget {
  const ElectChain({super.key});

  @override
  State<ElectChain> createState() => _ElectChainState();
}

class _ElectChainState extends State<ElectChain> with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  late final ElectionController _elections;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _elections = Get.isRegistered<ElectionController>()
        ? Get.find<ElectionController>()
        : Get.put(ElectionController(), permanent: true);
    _elections.refreshAll();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.indigo[50],
      appBar: AppBar(
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        title: const Text('VotingSystem'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => Get.find<AuthController>().signOut(),
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: Colors.white,
          tabs: const [
            Tab(icon: Icon(Icons.how_to_vote), text: 'Vote'),
            Tab(icon: Icon(Icons.admin_panel_settings), text: 'My elections'),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _elections.refreshAll,
        child: TabBarView(
          controller: _tabs,
          children: const [
            _InvitedTab(),
            _OwnedTab(),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('New election'),
        onPressed: () async {
          await Get.to(() => const NewVote());
          _elections.refreshAll();
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tab: elections the user has been invited to (voter view).
// ---------------------------------------------------------------------------

class _InvitedTab extends StatelessWidget {
  const _InvitedTab();

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<ElectionController>();
    return Obx(() {
      final all = controller.invitedElections;
      if (all.isEmpty) {
        return const _EmptyState(
          icon: Icons.inbox,
          title: 'No invitations yet',
          subtitle: 'When an organizer invites you with this email, the election will appear here.',
        );
      }
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: all.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final e = all[index];
          final voted = controller.hasVoted(e.id);
          return _ElectionCard(
            election: e,
            trailing: _voterBadge(e, voted),
            onTap: () => _handleVoterTap(e, voted),
          );
        },
      );
    });
  }

  Widget _voterBadge(ElectionModel e, bool voted) {
    if (voted)            return const _Badge(label: 'Voted',    color: Colors.green);
    if (e.isClosed)       return const _Badge(label: 'Closed',   color: Colors.grey);
    if (e.isOpen)         return const _Badge(label: 'Vote now', color: Colors.indigo);
    return                       const _Badge(label: 'Pending',  color: Colors.orange);
  }

  void _handleVoterTap(ElectionModel e, bool voted) {
    if (voted) {
      Get.snackbar('Already voted',
          'You have already voted in this election. Results appear once it closes.',
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    if (!e.isOpen) {
      Get.snackbar('Not open yet',
          'Voting opens ${DateFormat('yyyy-MM-dd HH:mm').format(e.startAt.toLocal())}.',
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    Get.to(() => CastVote(election: e));
  }
}

// ---------------------------------------------------------------------------
// Tab: elections the user owns (organizer view).
// ---------------------------------------------------------------------------

class _OwnedTab extends StatelessWidget {
  const _OwnedTab();

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<ElectionController>();
    return Obx(() {
      final all = controller.myElections;
      if (all.isEmpty) {
        return const _EmptyState(
          icon: Icons.add_box,
          title: 'No elections yet',
          subtitle: 'Tap “New election” to create one.',
        );
      }
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: all.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final e = all[index];
          return _ElectionCard(
            election: e,
            trailing: _ownerBadge(e),
            onTap: () => _handleOwnerTap(e),
          );
        },
      );
    });
  }

  Widget _ownerBadge(ElectionModel e) {
    if (e.isDraft)  return const _Badge(label: 'Draft',  color: Colors.orange);
    if (e.isOpen)   return const _Badge(label: 'Open',   color: Colors.indigo);
    return                  const _Badge(label: 'Closed', color: Colors.grey);
  }

  void _handleOwnerTap(ElectionModel e) {
    if (e.isDraft) {
      Get.to(() => AddCandidate(election: e));
    } else {
      Get.to(() => VoteDashboard(election: e));
    }
  }
}

// ---------------------------------------------------------------------------
// Shared widgets
// ---------------------------------------------------------------------------

class _ElectionCard extends StatelessWidget {
  final ElectionModel election;
  final Widget        trailing;
  final VoidCallback  onTap;

  const _ElectionCard({
    required this.election,
    required this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('yyyy-MM-dd HH:mm');
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(election.title,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    if (election.description?.isNotEmpty ?? false) ...[
                      const SizedBox(height: 2),
                      Text(election.description!,
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.black54)),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      '${fmt.format(election.startAt.toLocal())} → ${fmt.format(election.endAt.toLocal())}',
                      style: const TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color  color;

  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color, width: 1),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String   title;
  final String   subtitle;

  const _EmptyState({required this.icon, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 80, 24, 24),
          child: Column(
            children: [
              Icon(icon, size: 80, color: Colors.indigo.shade300),
              const SizedBox(height: 16),
              Text(title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.black54)),
            ],
          ),
        ),
      ],
    );
  }
}
