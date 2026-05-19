import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../controllers/election_controller.dart';
import '../models/election_model.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';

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
    Get.back();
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
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36, height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderStrong,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const Text(
              'Add a photo',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImage(ImageSource.gallery),
                    icon: const Icon(Icons.image_outlined),
                    label: const Text('Gallery'),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImage(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Camera'),
                  ),
                ),
              ],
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
      appBar: AppBar(title: const Text('Add candidate')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Form(
                key: _formKey,
                child: AppCard(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(child: _AvatarPicker(
                        bytes: _pickedBytes,
                        onTap: _openPickSheet,
                      )),
                      const SizedBox(height: AppSpacing.lg),
                      TextFormField(
                        controller: _nameCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Candidate name',
                          prefixIcon: Icon(Icons.person_outline_rounded),
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'Required';
                          if (v.trim().length < 2) return 'At least 2 characters';
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: _descCtrl,
                        maxLines: 3,
                        minLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Short statement (optional)',
                          alignLabelWithHint: true,
                          prefixIcon: Padding(
                            padding: EdgeInsets.only(bottom: 24),
                            child: Icon(Icons.edit_note_rounded),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      ElevatedButton.icon(
                        onPressed: _submitting ? null : _onSubmit,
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
                        label: const Text('Save candidate'),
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

class _AvatarPicker extends StatelessWidget {
  final Uint8List? bytes;
  final VoidCallback onTap;
  const _AvatarPicker({required this.bytes, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(70),
      child: Container(
        width: 120, height: 120,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.primarySurface,
          image: bytes == null
              ? null
              : DecorationImage(image: MemoryImage(bytes!), fit: BoxFit.cover),
          border: Border.all(color: AppColors.borderStrong, width: 1.5),
        ),
        child: bytes != null
            ? null
            : const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_a_photo_outlined,
                      size: 30, color: AppColors.primary),
                  SizedBox(height: 4),
                  Text(
                    'Add photo',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
