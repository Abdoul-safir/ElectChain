import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../cubits/organization/organization_cubit.dart';
import '../models/organization_model.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';

class CreateOrganization extends StatefulWidget {
  const CreateOrganization({super.key});

  @override
  State<CreateOrganization> createState() => _CreateOrganizationState();
}

class _CreateOrganizationState extends State<CreateOrganization> {
  final _formKey  = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _slugCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _slugCtrl.dispose();
    super.dispose();
  }

  Future<void> _onCreate() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    final OrganizationModel? org =
        await context.read<OrganizationCubit>().createOrganization(
      name: _nameCtrl.text.trim(),
      slug: _slugCtrl.text.trim().isEmpty ? null : _slugCtrl.text.trim(),
    );
    if (mounted) setState(() => _submitting = false);
    if (org != null && mounted) {
      context.go('/organizations/${org.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New organization')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AppSectionTitle(
                      title: 'Organization details',
                      subtitle: 'Members of this organization will be automatically eligible to vote in every election it hosts.',
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppCard(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        children: [
                          TextFormField(
                            controller: _nameCtrl,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Name',
                              hintText: 'e.g. North End HOA',
                              prefixIcon: Icon(Icons.business_outlined),
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return 'Required';
                              if (v.trim().length < 2) return 'At least 2 characters';
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.md),
                          TextFormField(
                            controller: _slugCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Slug (optional)',
                              hintText: 'north-end-hoa',
                              prefixIcon: Icon(Icons.tag_rounded),
                              helperText: 'Lowercase, dashes only. Used in URLs.',
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return null;
                              if (!RegExp(r'^[a-z0-9-]+$').hasMatch(v.trim())) {
                                return 'Only lowercase letters, digits, and dashes';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    ElevatedButton.icon(
                      onPressed: _submitting ? null : _onCreate,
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
                      label: const Text('Create and invite members'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
