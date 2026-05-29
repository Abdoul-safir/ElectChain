import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../blocs/auth/auth_bloc.dart';
import '../blocs/auth/auth_state.dart';
import '../models/candidate_model.dart';
import '../models/election_model.dart';
import '../services/pdf_export_service.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';

class VoteReceiptScreen extends StatefulWidget {
  final ElectionModel  election;
  final CandidateModel candidate;
  final String         receiptToken;
  final DateTime       castAt;

  const VoteReceiptScreen({
    super.key,
    required this.election,
    required this.candidate,
    required this.receiptToken,
    required this.castAt,
  });

  @override
  State<VoteReceiptScreen> createState() => _VoteReceiptScreenState();
}

class _VoteReceiptScreenState extends State<VoteReceiptScreen> {
  bool _downloading = false;

  Future<void> _downloadPdf() async {
    setState(() => _downloading = true);
    try {
      final authState = context.read<AuthBloc>().state;
      final profile =
          authState is AuthAuthenticated ? authState.user : null;
      final email = Supabase.instance.client.auth.currentUser?.email;

      final bytes = await PdfExportService.instance.buildVoteReceipt(
        election:     widget.election,
        candidate:    widget.candidate,
        receiptToken: widget.receiptToken,
        castAt:       widget.castAt,
        voterName:    profile?.name,
        voterEmail:   email,
      );

      final filename =
          'vote-receipt-${widget.election.title.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}.pdf';
      await Printing.sharePdf(bytes: bytes, filename: filename);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not generate PDF: $e')),
      );
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('EEE, d MMM y • HH:mm');

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.home_outlined),
          tooltip: 'Home',
          onPressed: () => context.go('/home'),
        ),
        title: const Text('Vote receipt'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl, AppSpacing.xl, AppSpacing.xl, AppSpacing.xxl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Hero confirmation
                  _ConfirmationHeader(electionTitle: widget.election.title),
                  const SizedBox(height: AppSpacing.xl),

                  // Receipt card
                  AppCard(
                    elevated: true,
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Text(
                              'RECEIPT',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.4,
                                color: AppColors.textMuted,
                              ),
                            ),
                            Spacer(),
                            AppStatusBadge(
                              kind: AppStatusKind.success,
                              icon: Icons.verified_outlined,
                              label: 'Recorded',
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        const Divider(),
                        const SizedBox(height: AppSpacing.xs),
                        AppInfoRow(label: 'Election', value: widget.election.title),
                        AppInfoRow(label: 'Choice',   value: widget.candidate.name),
                        AppInfoRow(
                          label: 'Cast at',
                          value: fmt.format(widget.castAt.toLocal()),
                        ),
                        AppInfoRow(
                          label: 'Receipt ID',
                          value: widget.receiptToken,
                          selectable: true,
                          trailing: IconButton(
                            tooltip: 'Copy',
                            icon: const Icon(Icons.copy_rounded, size: 18),
                            color: AppColors.textMuted,
                            onPressed: () {
                              Clipboard.setData(
                                ClipboardData(text: widget.receiptToken),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Receipt ID copied'),
                                  duration: Duration(seconds: 2),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: AppSpacing.lg),

                  const AppNoticeBanner(
                    icon: Icons.lock_outline,
                    kind: AppStatusKind.info,
                    message:
                      'Your Receipt ID lets you confirm later that your vote '
                      'was counted, without revealing how you voted.',
                  ),

                  const SizedBox(height: AppSpacing.xl),

                  ElevatedButton.icon(
                    onPressed: _downloading ? null : _downloadPdf,
                    icon: _downloading
                        ? const SizedBox(
                            height: 18, width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : const Icon(Icons.download_rounded),
                    label: Text(_downloading
                        ? 'Preparing PDF…'
                        : 'Download receipt PDF'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton.icon(
                    onPressed: () => context.go('/home'),
                    icon: const Icon(Icons.home_outlined),
                    label: const Text('Back to home'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ConfirmationHeader extends StatelessWidget {
  final String electionTitle;
  const _ConfirmationHeader({required this.electionTitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 76, height: 76,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.successSurface,
            border: Border.all(color: AppColors.success.withValues(alpha: 0.25), width: 2),
          ),
          child: const Icon(Icons.check_rounded, color: AppColors.success, size: 40),
        ),
        const SizedBox(height: AppSpacing.lg),
        const Text(
          'Vote recorded',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          electionTitle,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 14,
            color: AppColors.textMuted,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
