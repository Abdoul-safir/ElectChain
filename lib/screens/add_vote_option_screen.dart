import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../controllers/election_controller.dart';
import '../models/election_model.dart';
import '../services/storage_service.dart';
import '../widgets/input_field.dart';

class AddVoteOptionScreen extends StatefulWidget {
  final ElectionModel election;

  const AddVoteOptionScreen({super.key, required this.election});

  @override
  State<AddVoteOptionScreen> createState() => _AddVoteOptionScreenState();
}

class _AddVoteOptionScreenState extends State<AddVoteOptionScreen> {
  final _formKey  = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  Uint8List? _pickedBytes;
  String?    _pickedName;
  String?    _pickedMime;
  bool       _submitting = false;

  late final ElectionController _controller;

  @override
  void initState() {
    super.initState();
    _controller = Get.find<ElectionController>();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    Get.back(); // close the bottom sheet
    final XFile? picked = await ImagePicker().pickImage(
      source: source,
      maxHeight: 600,
      maxWidth: 600,
      imageQuality: 85,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    setState(() {
      _pickedBytes = bytes;
      _pickedName  = picked.name;
      _pickedMime  = picked.mimeType ?? 'image/jpeg';
    });
  }

  void _openPickSheet() {
    Get.bottomSheet(
      Container(
        color: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            ElevatedButton.icon(
              onPressed: () => _pickImage(ImageSource.gallery),
              icon: const Icon(Icons.image_outlined),
              label: const Text('Gallery'),
            ),
            ElevatedButton.icon(
              onPressed: () => _pickImage(ImageSource.camera),
              icon: const Icon(Icons.camera_enhance),
              label: const Text('Camera'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _onSubmit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);

    String? avatarUrl;
    try {
      if (_pickedBytes != null) {
        avatarUrl = await StorageService.instance.uploadCandidateImage(
          electionId:  widget.election.id,
          fileName:    _pickedName ?? 'candidate.jpg',
          bytes:       _pickedBytes!,
          contentType: _pickedMime ?? 'image/jpeg',
        );
      }
    } catch (e) {
      if (mounted) setState(() => _submitting = false);
      Get.snackbar('Image upload failed', e.toString());
      return;
    }

    final candidate = await _controller.addCandidate(
      electionId:  widget.election.id,
      name:        _nameCtrl.text.trim(),
      description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
      avatarUrl:   avatarUrl,
    );

    if (mounted) setState(() => _submitting = false);
    if (candidate != null && mounted) Get.back();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.indigo[100],
      appBar: AppBar(
        title: const Text('Add candidate'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _formKey,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      InkWell(
                        onTap: _openPickSheet,
                        child: CircleAvatar(
                          radius: 70,
                          backgroundColor: Colors.white,
                          backgroundImage: _pickedBytes == null
                              ? null
                              : MemoryImage(_pickedBytes!),
                          child: _pickedBytes != null
                              ? null
                              : const Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.account_circle, size: 72,
                                        color: Colors.indigo),
                                    Text('Add photo'),
                                  ],
                                ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      InputField(
                        controller: _nameCtrl,
                        hintText: 'Candidate name',
                        prefixIcon: Icons.person,
                        minLength: 2,
                      ),
                      InputField(
                        controller: _descCtrl,
                        hintText: 'Short statement (optional)',
                        prefixIcon: Icons.edit,
                        type: TextInputType.multiline,
                        required: false,
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: _submitting ? null : _onSubmit,
                          icon: _submitting
                              ? const SizedBox(
                                  height: 16, width: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.check),
                          label: const Text('Save candidate'),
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
