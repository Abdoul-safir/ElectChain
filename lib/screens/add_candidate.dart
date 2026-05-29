import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../cubits/election/election_cubit.dart';
import '../utils/messenger.dart';
import '../models/candidate_model.dart';
import '../models/election_model.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';

class AddCandidate extends StatefulWidget {
  final ElectionModel election;

  const AddCandidate({super.key, required this.election});

  @override
  State<AddCandidate> createState() => _AddCandidateState();
}

class _AddCandidateState extends State<AddCandidate> {
  int _candidateCount = 0;
  int _invitedCount   = 0;
  bool _openingElection = false;

  ElectionCubit get _cubit => context.read<ElectionCubit>();

  @override
  void initState() {
    super.initState();
    _refreshCounts();
  }

  Future<void> _refreshCounts() async {
    final invited = await _cubit.countInvitedVoters(widget.election.id);
    if (mounted) setState(() => _invitedCount = invited);
  }

  Future<void> _onAddCandidate() async {
    await context.push(
      '/elections/${widget.election.id}/candidates/add',
      extra: widget.election,
    );
    _refreshCounts();
  }

  Future<void> _onManageVoters() async {
    final added = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (ctx) => _VoterImportSheet(election: widget.election),
    );
    if (added != null && added > 0) {
      showAppSnackBar('$added invitation(s) saved.', title: 'Voters added');
      _refreshCounts();
    }
  }

  Future<void> _onOpenElection() async {
    final fmt = DateFormat('d MMM y, HH:mm');
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Open this election?'),
        content: Text(
          'Once opened, $_invitedCount invited voter(s) can cast ballots '
          'from ${fmt.format(widget.election.startAt.toLocal())} to '
          '${fmt.format(widget.election.endAt.toLocal())}. '
          'Candidates and voters can no longer be added after opening.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Open'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() => _openingElection = true);
    final ok = await _cubit.openElection(widget.election.id);
    if (mounted) setState(() => _openingElection = false);
    if (ok && mounted) context.pop();
  }

  bool get _canOpen =>
      _candidateCount >= 2 && _invitedCount >= 1 && !_openingElection;

  String? get _openBlockedReason {
    if (_openingElection) return null;
    if (_candidateCount < 2) return 'Add at least 2 candidates';
    if (_invitedCount  < 1) return 'Invite at least 1 voter';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.election.title),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppColors.border),
        ),
      ),
      body: StreamBuilder<List<CandidateModel>>(
        stream: _cubit.watchCandidates(widget.election.id),
        builder: (context, snapshot) {
          final candidates = snapshot.data ?? const <CandidateModel>[];
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && candidates.length != _candidateCount) {
              setState(() => _candidateCount = candidates.length);
            }
          });

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
                  child: Row(
                    children: [
                      Expanded(
                        child: AppMetricCard(
                          icon: Icons.group_outlined,
                          label: 'Candidates',
                          value: '$_candidateCount',
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: AppMetricCard(
                          icon: Icons.mail_outline_rounded,
                          label: 'Invited voters',
                          value: '$_invitedCount',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.sm),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _onManageVoters,
                          icon: const Icon(Icons.upload_file_outlined),
                          label: const Text('Invite voters'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _canOpen ? _onOpenElection : null,
                          icon: _openingElection
                              ? const SizedBox(
                                  height: 18, width: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white),
                                  ),
                                )
                              : const Icon(Icons.lock_open_rounded),
                          label: const Text('Open election'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_openBlockedReason != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xs),
                    child: AppNoticeBanner(
                      icon: Icons.info_outline_rounded,
                      kind: AppStatusKind.warning,
                      message:
                        'Before you can open: ${_openBlockedReason!.toLowerCase()}.',
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
                  child: AppSectionTitle(
                    title: 'Candidates',
                    subtitle: candidates.isEmpty
                        ? 'No candidates yet'
                        : '${candidates.length} added',
                  ),
                ),
              ),
              if (candidates.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: AppEmptyState(
                    icon: Icons.group_add_outlined,
                    title: 'No candidates yet',
                    message: 'Add at least two candidates before opening this election.',
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, 110),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 200,
                      mainAxisSpacing: AppSpacing.md,
                      crossAxisSpacing: AppSpacing.md,
                      childAspectRatio: 0.85,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final c = candidates[index];
                        return CandidateBox(
                          name:        c.name,
                          description: c.description,
                          avatarUrl:   c.avatarUrl,
                        );
                      },
                      childCount: candidates.length,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _onAddCandidate,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 1,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Add candidate'),
      ),
    );
  }
}

class _VoterImportSheet extends StatefulWidget {
  final ElectionModel election;

  const _VoterImportSheet({required this.election});

  @override
  State<_VoterImportSheet> createState() => _VoterImportSheetState();
}

class _VoterImportSheetState extends State<_VoterImportSheet> {
  final _pasteCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _pasteCtrl.dispose();
    super.dispose();
  }

  List<String> _parseEmails(String raw) {
    return raw
        .split(RegExp(r'[\s,;]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  Future<void> _onPickCsv() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv', 'txt'],
      withData: true,
    );
    final file = result?.files.firstOrNull;
    if (file?.bytes == null) return;

    final text = utf8.decode(file!.bytes!);
    final rows = const CsvToListConverter(eol: '\n', shouldParseNumbers: false)
        .convert(text);
    final emails = rows
        .expand((row) => row.map((cell) => cell.toString()))
        .toList();

    _pasteCtrl.text = [_pasteCtrl.text.trim(), emails.join('\n')]
        .where((s) => s.isNotEmpty)
        .join('\n');
    setState(() {});
  }

  Future<void> _onImport() async {
    final emails = _parseEmails(_pasteCtrl.text);
    if (emails.isEmpty) {
      showAppSnackBar('Paste emails or pick a CSV.', title: 'Nothing to import');
      return;
    }
    setState(() => _submitting = true);
    final added = await context.read<ElectionCubit>().inviteVoters(
      electionId: widget.election.id,
      emails:     emails,
    );
    if (mounted) setState(() => _submitting = false);
    Navigator.of(context).pop(added);
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, AppSpacing.lg + viewInsets),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36, height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderStrong,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const Text(
            'Invite voters',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          const Text(
            'Paste one email per line, or upload a CSV. Invited voters can vote with that email once the election is open.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 13.5, height: 1.4),
          ),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: _pasteCtrl,
            maxLines: 8,
            minLines: 4,
            style: const TextStyle(fontSize: 14),
            decoration: const InputDecoration(
              hintText: 'alice@example.com\nbob@example.com',
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _submitting ? null : _onPickCsv,
                  icon: const Icon(Icons.attach_file_rounded),
                  label: const Text('Pick CSV'),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _submitting ? null : _onImport,
                  icon: _submitting
                      ? const SizedBox(
                          height: 18, width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white),
                          ),
                        )
                      : const Icon(Icons.check_rounded),
                  label: const Text('Import'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
