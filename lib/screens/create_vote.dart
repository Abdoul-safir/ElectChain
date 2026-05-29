import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../cubits/election/election_cubit.dart';
import '../cubits/organization/organization_cubit.dart';
import '../cubits/organization/organization_state.dart';
import '../models/election_model.dart';
import '../models/organization_model.dart';
import '../theme/app_theme.dart';
import '../utils/messenger.dart';
import '../widgets/widgets.dart';

class NewVote extends StatefulWidget {
  const NewVote({super.key});

  @override
  State<NewVote> createState() => _NewVoteState();
}

class _NewVoteState extends State<NewVote> {
  final _formKey   = GlobalKey<FormState>();
  final _nameCtrl  = TextEditingController();
  final _descCtrl  = TextEditingController();
  final _startCtrl = TextEditingController();
  final _endCtrl   = TextEditingController();
  bool _hideLive   = true;
  bool _submitting = false;
  String? _selectedOrgId;

  @override
  void initState() {
    super.initState();
    context.read<OrganizationCubit>().loadAll();
    _nameCtrl .addListener(_pingRebuild);
    _startCtrl.addListener(_pingRebuild);
    _endCtrl  .addListener(_pingRebuild);
  }

  void _pingRebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _nameCtrl .removeListener(_pingRebuild);
    _startCtrl.removeListener(_pingRebuild);
    _endCtrl  .removeListener(_pingRebuild);
    _nameCtrl .dispose();
    _descCtrl .dispose();
    _startCtrl.dispose();
    _endCtrl  .dispose();
    super.dispose();
  }

  List<OrganizationModel> _eligibleOrgs(OrganizationState orgState) =>
      orgState.organizations.where((o) => o.amAdmin).toList();

  DateTime? get _startAt => DateTime.tryParse(_startCtrl.text);
  DateTime? get _endAt   => DateTime.tryParse(_endCtrl.text);

  String? get _dateError {
    final s = _startAt, e = _endAt;
    if (s == null || e == null) return null;
    if (!e.isAfter(s)) return 'Voting must close after it opens';
    if (e.difference(s) < const Duration(minutes: 5)) {
      return 'Window must be at least 5 minutes';
    }
    return null;
  }

  bool get _canSubmit =>
      !_submitting &&
      _selectedOrgId != null &&
      _nameCtrl.text.trim().length >= 3 &&
      _startAt != null && _endAt != null &&
      _dateError == null;

  Future<void> _onCreate() async {
    if (!_formKey.currentState!.validate()) return;
    if (_dateError != null) {
      showAppSnackBar(_dateError!, title: 'Invalid dates');
      return;
    }
    if (_selectedOrgId == null) {
      showAppSnackBar(
        'Choose an organization to host the election.',
        title: 'Pick a host',
      );
      return;
    }

    setState(() => _submitting = true);
    final ElectionModel? election =
        await context.read<ElectionCubit>().createDraft(
      title:           _nameCtrl.text.trim(),
      description:     _descCtrl.text.trim().isEmpty
                          ? null : _descCtrl.text.trim(),
      startAt:         _startAt!,
      endAt:           _endAt!,
      hideLiveResults: _hideLive,
      organizationId:  _selectedOrgId,
    );
    if (mounted) setState(() => _submitting = false);

    if (election != null && mounted) {
      context.go('/elections/${election.id}/setup', extra: election);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create election')),
      body: SafeArea(
        child: Center(
          child: BlocBuilder<OrganizationCubit, OrganizationState>(
            builder: (context, orgState) {
            final eligibleOrgs = _eligibleOrgs(orgState);
            // Auto-select the only option, or the first time the list arrives.
            if (_selectedOrgId == null && eligibleOrgs.isNotEmpty) {
              _selectedOrgId = eligibleOrgs.first.id;
            }
            // Drop the selection if the org disappeared.
            if (_selectedOrgId != null &&
                !eligibleOrgs.any((o) => o.id == _selectedOrgId)) {
              _selectedOrgId = eligibleOrgs.isEmpty ? null : eligibleOrgs.first.id;
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Form(
                  key: _formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _StepHeader(
                        step: 1, total: 3,
                        title: 'Host organization',
                        subtitle: 'Members of this organization will be automatically eligible.',
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (eligibleOrgs.isEmpty)
                        _NoOrgsCard()
                      else if (eligibleOrgs.length == 1)
                        _SingleOrgCard(org: eligibleOrgs.first)
                      else
                        _OrgPicker(
                          orgs: eligibleOrgs,
                          selectedId: _selectedOrgId,
                          onChanged: (id) => setState(() => _selectedOrgId = id),
                        ),

                      const SizedBox(height: AppSpacing.xl),
                      const _StepHeader(
                        step: 2, total: 3,
                        title: 'Election details',
                        subtitle: 'What is being decided?',
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppCard(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          children: [
                            TextFormField(
                              controller: _nameCtrl,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: const InputDecoration(
                                labelText: 'Election title',
                                hintText: 'e.g. Board chair 2026',
                                prefixIcon: Icon(Icons.title_rounded),
                              ),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) return 'Required';
                                if (v.trim().length < 3) return 'At least 3 characters';
                                return null;
                              },
                            ),
                            const SizedBox(height: AppSpacing.md),
                            TextFormField(
                              controller: _descCtrl,
                              maxLines: 3, minLines: 2,
                              decoration: const InputDecoration(
                                labelText: 'Description (optional)',
                                hintText: 'Briefly explain what this election decides.',
                                alignLabelWithHint: true,
                                prefixIcon: Padding(
                                  padding: EdgeInsets.only(bottom: 24),
                                  child: Icon(Icons.description_outlined),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: AppSpacing.xl),
                      const _StepHeader(
                        step: 3, total: 3,
                        title: 'Schedule and visibility',
                        subtitle: 'When does voting open and close, and when do results unlock?',
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppCard(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            VoteDate(
                              controller: _startCtrl,
                              title: 'Voting opens',
                              hint: 'Pick a start date and time',
                              prefixIcon: Icons.event_available_outlined,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            VoteDate(
                              controller: _endCtrl,
                              title: 'Voting closes',
                              hint: 'Pick an end date and time',
                              prefixIcon: Icons.event_busy_outlined,
                              earliest: _startAt,
                            ),
                            if (_dateError != null) ...[
                              const SizedBox(height: AppSpacing.sm),
                              AppNoticeBanner(
                                icon: Icons.error_outline_rounded,
                                kind: AppStatusKind.danger,
                                message: _dateError!,
                              ),
                            ] else if (_startAt != null && _endAt != null) ...[
                              const SizedBox(height: AppSpacing.sm),
                              _DurationChip(start: _startAt!, end: _endAt!),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                        child: SwitchListTile(
                          value: _hideLive,
                          onChanged: (v) => setState(() => _hideLive = v),
                          activeThumbColor: AppColors.primary,
                          title: const Text(
                            'Hide live results until close',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: const Text(
                            'Recommended. Prevents strategic timing of the close.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md),
                        ),
                      ),

                      if (_selectedOrgId != null
                          && _nameCtrl.text.trim().isNotEmpty
                          && _startAt != null && _endAt != null
                          && _dateError == null) ...[
                        const SizedBox(height: AppSpacing.xl),
                        _SummaryCard(
                          org: orgState.byId(_selectedOrgId!)!,
                          title: _nameCtrl.text.trim(),
                          start: _startAt!,
                          end: _endAt!,
                          hideLive: _hideLive,
                        ),
                      ],

                      const SizedBox(height: AppSpacing.xl),
                      ElevatedButton.icon(
                        onPressed: _canSubmit ? _onCreate : null,
                        icon: _submitting
                            ? const SizedBox(
                                height: 18, width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white),
                                ),
                              )
                            : const Icon(Icons.arrow_forward_rounded),
                        label: const Text('Continue to candidates'),
                      ),
                    ],
                  ),
                ),
              ),
            );
            },
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Step header — labelled "Step 1 of 3" etc. so the form feels like a wizard.
// ---------------------------------------------------------------------------

class _StepHeader extends StatelessWidget {
  final int step;
  final int total;
  final String title;
  final String subtitle;
  const _StepHeader({
    required this.step,
    required this.total,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 28, height: 28,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Center(
            child: Text(
              '$step',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    'Step $step of $total',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NoOrgsCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppNoticeBanner(
            icon: Icons.business_outlined,
            kind: AppStatusKind.warning,
            message:
              'You need to be the owner or admin of an organization before you '
              'can host an election. Create an organization first.',
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            onPressed: () => context.push('/organizations/new'),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Create an organization'),
          ),
        ],
      ),
    );
  }
}

class _SingleOrgCard extends StatelessWidget {
  final OrganizationModel org;
  const _SingleOrgCard({required this.org});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      color: AppColors.primarySurface,
      borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      child: Row(
        children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: const Icon(Icons.business_rounded,
                color: Colors.white, size: 18),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  org.name,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                Text(
                  '${org.memberCount ?? '–'} member'
                  '${org.memberCount == 1 ? '' : 's'} '
                  '· auto-eligible as voters',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          AppStatusBadge(
            kind: AppStatusKind.info,
            icon: org.amOwner ? Icons.workspace_premium_outlined : Icons.shield_outlined,
            label: org.myRole?.label ?? 'Admin',
          ),
        ],
      ),
    );
  }
}

class _OrgPicker extends StatelessWidget {
  final List<OrganizationModel> orgs;
  final String? selectedId;
  final void Function(String) onChanged;

  const _OrgPicker({
    required this.orgs,
    required this.selectedId,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final org in orgs)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: AppCard(
              onTap: () => onChanged(org.id),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg, vertical: AppSpacing.md),
              color: org.id == selectedId
                  ? AppColors.primarySurface : AppColors.surface,
              borderSide: BorderSide(
                color: org.id == selectedId
                    ? AppColors.primary : AppColors.border,
                width: org.id == selectedId ? 1.5 : 1,
              ),
              child: Row(
                children: [
                  Container(
                    width: 36, height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: const Icon(Icons.business_rounded,
                        color: AppColors.primary, size: 18),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          org.name,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: org.id == selectedId
                                ? AppColors.primary
                                : AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          '${org.memberCount ?? '–'} member'
                          '${org.memberCount == 1 ? '' : 's'} · ${org.myRole?.label ?? 'Member'}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _Radio(selected: org.id == selectedId),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Radio extends StatelessWidget {
  final bool selected;
  const _Radio({required this.selected});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      width: 20, height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? AppColors.primary : Colors.transparent,
        border: Border.all(
          color: selected ? AppColors.primary : AppColors.borderStrong,
          width: 2,
        ),
      ),
      child: selected
          ? const Icon(Icons.check_rounded, color: Colors.white, size: 12)
          : null,
    );
  }
}

class _DurationChip extends StatelessWidget {
  final DateTime start;
  final DateTime end;
  const _DurationChip({required this.start, required this.end});

  String _humanize(Duration d) {
    if (d.inDays > 0) {
      final h = d.inHours % 24;
      return h == 0 ? '${d.inDays} day${d.inDays == 1 ? '' : 's'}'
          : '${d.inDays} day${d.inDays == 1 ? '' : 's'} $h h';
    }
    if (d.inHours > 0) {
      final m = d.inMinutes % 60;
      return m == 0 ? '${d.inHours} hour${d.inHours == 1 ? '' : 's'}'
          : '${d.inHours} h $m min';
    }
    return '${d.inMinutes} min';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.successSurface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        children: [
          const Icon(Icons.timelapse_rounded,
              color: AppColors.success, size: 16),
          const SizedBox(width: AppSpacing.sm),
          Text(
            'Voting window: ${_humanize(end.difference(start))}',
            style: const TextStyle(
              color: AppColors.success,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final OrganizationModel org;
  final String title;
  final DateTime start;
  final DateTime end;
  final bool hideLive;
  const _SummaryCard({
    required this.org,
    required this.title,
    required this.start,
    required this.end,
    required this.hideLive,
  });

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('EEE, d MMM y · HH:mm');
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      color: AppColors.surfaceMuted,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'REVIEW',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppInfoRow(label: 'Hosting',  value: org.name),
          AppInfoRow(label: 'Election', value: title),
          AppInfoRow(label: 'Opens',    value: fmt.format(start.toLocal())),
          AppInfoRow(label: 'Closes',   value: fmt.format(end.toLocal())),
          AppInfoRow(
            label: 'Results',
            value: hideLive
                ? 'Hidden until close'
                : 'Visible live to voters',
          ),
        ],
      ),
    );
  }
}
