import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/election_controller.dart';
import '../models/candidate_model.dart';
import '../models/election_model.dart';
import '../widgets/candidate_box.dart';
import 'add_vote_option_screen.dart';

class AddCandidate extends StatefulWidget {
  final ElectionModel election;

  const AddCandidate({super.key, required this.election});

  @override
  State<AddCandidate> createState() => _AddCandidateState();
}

class _AddCandidateState extends State<AddCandidate> {
  late final ElectionController _controller;
  int _candidateCount = 0;
  int _invitedCount   = 0;
  bool _openingElection = false;

  @override
  void initState() {
    super.initState();
    _controller = Get.find<ElectionController>();
    _refreshCounts();
  }

  Future<void> _refreshCounts() async {
    final invited = await _controller.countInvitedVoters(widget.election.id);
    if (mounted) setState(() => _invitedCount = invited);
  }

  Future<void> _onAddCandidate() async {
    await Get.to(() => AddVoteOptionScreen(election: widget.election));
    _refreshCounts();
  }

  Future<void> _onManageVoters() async {
    final added = await Get.bottomSheet<int>(
      _VoterImportSheet(election: widget.election, controller: _controller),
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
    );
    if (added != null && added > 0) {
      Get.snackbar('Voters added', '$added invitation(s) saved.');
      _refreshCounts();
    }
  }

  Future<void> _onOpenElection() async {
    final confirm = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Open this election?'),
        content: Text(
          'Once opened, ${_invitedCount} invited voter(s) can cast ballots '
          'from ${widget.election.startAt.toLocal()} to ${widget.election.endAt.toLocal()}. '
          'Candidates and voters can no longer be added cleanly after opening.',
        ),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Get.back(result: true),  child: const Text('Open')),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() => _openingElection = true);
    final ok = await _controller.openElection(widget.election.id);
    if (mounted) setState(() => _openingElection = false);
    if (ok) Get.back();
  }

  bool get _canOpen =>
      _candidateCount >= 2 && _invitedCount >= 1 && !_openingElection;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.election.title),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: _MetricChip(
                    icon: Icons.group,
                    label: 'Candidates',
                    value: '$_candidateCount',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MetricChip(
                    icon: Icons.mail,
                    label: 'Invited voters',
                    value: '$_invitedCount',
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _onManageVoters,
                    icon: const Icon(Icons.upload_file),
                    label: const Text('Import voters'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _canOpen ? _onOpenElection : null,
                    icon: _openingElection
                        ? const SizedBox(
                            height: 16, width: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.lock_open),
                    label: const Text('Open election'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: StreamBuilder<List<CandidateModel>>(
              stream: _controller.watchCandidates(widget.election.id),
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
                if (candidates.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.group_add, size: 80, color: Colors.indigo),
                          SizedBox(height: 16),
                          Text(
                            'No candidates yet',
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Add at least two candidates before opening this election.',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 220,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.85,
                  ),
                  itemCount: candidates.length,
                  itemBuilder: (context, index) {
                    final c = candidates[index];
                    return CandidateBox(
                      name:        c.name,
                      description: c.description,
                      avatarUrl:   c.avatarUrl,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _onAddCandidate,
        backgroundColor: Colors.indigo,
        icon: const Icon(Icons.person_add),
        label: const Text('Add candidate'),
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  final IconData icon;
  final String   label;
  final String   value;

  const _MetricChip({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.indigo),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VoterImportSheet extends StatefulWidget {
  final ElectionModel       election;
  final ElectionController  controller;

  const _VoterImportSheet({required this.election, required this.controller});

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
      Get.snackbar('Nothing to import', 'Paste emails or pick a CSV.');
      return;
    }
    setState(() => _submitting = true);
    final added = await widget.controller.inviteVoters(
      electionId: widget.election.id,
      emails:     emails,
    );
    if (mounted) setState(() => _submitting = false);
    Get.back(result: added);
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 16 + viewInsets),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Invite voters',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Paste one email per line, or upload a CSV. Invited voters can vote with that email once the election is open.',
            style: TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _pasteCtrl,
            maxLines: 8,
            minLines: 4,
            decoration: InputDecoration(
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              hintText: 'alice@example.com\nbob@example.com',
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _submitting ? null : _onPickCsv,
                  icon: const Icon(Icons.attach_file),
                  label: const Text('Pick CSV'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _submitting ? null : _onImport,
                  icon: _submitting
                      ? const SizedBox(
                          height: 16, width: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check),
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
