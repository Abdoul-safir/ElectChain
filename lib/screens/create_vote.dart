import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/election_controller.dart';
import '../models/election_model.dart';
import '../widgets/input_field.dart';
import '../widgets/date_picker.dart';
import 'add_candidate.dart';

class NewVote extends StatefulWidget {
  const NewVote({super.key});

  @override
  State<NewVote> createState() => _NewVoteState();
}

class _NewVoteState extends State<NewVote> {
  final _formKey      = GlobalKey<FormState>();
  final _nameCtrl     = TextEditingController();
  final _descCtrl     = TextEditingController();
  final _startCtrl    = TextEditingController();
  final _endCtrl      = TextEditingController();
  bool  _hideLive     = true;
  bool  _submitting   = false;

  late final ElectionController _controller;

  @override
  void initState() {
    super.initState();
    _controller = Get.isRegistered<ElectionController>()
        ? Get.find<ElectionController>()
        : Get.put(ElectionController(), permanent: true);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _startCtrl.dispose();
    _endCtrl.dispose();
    super.dispose();
  }

  Future<void> _onCreate() async {
    if (!_formKey.currentState!.validate()) return;
    if (_startCtrl.text.isEmpty || _endCtrl.text.isEmpty) {
      Get.snackbar('Missing dates', 'Pick both start and end times.');
      return;
    }

    setState(() => _submitting = true);
    final ElectionModel? election = await _controller.createDraft(
      title:           _nameCtrl.text.trim(),
      description:     _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
      startAt:         DateTime.parse(_startCtrl.text),
      endAt:           DateTime.parse(_endCtrl.text),
      hideLiveResults: _hideLive,
    );
    if (mounted) setState(() => _submitting = false);

    if (election != null) {
      Get.off(() => AddCandidate(election: election));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.indigo[100],
      appBar: AppBar(
        title: const Text('Create election'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Form(
                key: _formKey,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 8),
                  child: Column(
                    children: [
                      InputField(
                        controller: _nameCtrl,
                        hintText: "Election title",
                        prefixIcon: Icons.title,
                        type: TextInputType.text,
                        minLength: 3,
                      ),
                      InputField(
                        controller: _descCtrl,
                        hintText: 'Short description',
                        prefixIcon: Icons.description,
                        type: TextInputType.multiline,
                        required: false,
                      ),
                      VoteDate(
                        controller: _startCtrl,
                        title: 'Voting opens',
                        hint: 'Pick a start date and time',
                        prefixIcon: Icons.event_available,
                      ),
                      VoteDate(
                        controller: _endCtrl,
                        title: 'Voting closes',
                        hint: 'Pick an end date and time',
                        prefixIcon: Icons.event_busy,
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        value: _hideLive,
                        onChanged: (v) => setState(() => _hideLive = v),
                        title: const Text('Hide live results until close'),
                        subtitle: const Text(
                          'Recommended. Prevents strategic timing of the close.',
                        ),
                        tileColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: _submitting ? null : _onCreate,
                          icon: _submitting
                              ? const SizedBox(
                                  height: 16, width: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.arrow_forward),
                          label: const Text('Create draft and add candidates'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
