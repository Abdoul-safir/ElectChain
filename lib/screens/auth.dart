import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/auth_controller.dart';
import '../widgets/input_field.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController     = TextEditingController();
  final _phoneController    = TextEditingController();
  final _emailController    = TextEditingController();
  final _passwordController = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _onSignUp() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);

    final ok = await Get.find<AuthController>().signUp(
      email:    _emailController.text.trim(),
      password: _passwordController.text,
      name:     _nameController.text.trim(),
      phone:    _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
    );

    if (mounted) setState(() => _submitting = false);
    if (ok) {
      final auth = Get.find<AuthController>();
      if (auth.isSignedIn) {
        // Email confirmation is disabled — user is already signed in.
        // Pop back to Root, which will rebuild to the home screen.
        Get.back();
      } else {
        Get.snackbar(
          'Check your email',
          'We sent a verification link. Confirm your address, then sign in.',
          snackPosition: SnackPosition.BOTTOM,
        );
        Get.back();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.indigo[100],
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 32),
                    Center(child: Image.asset('assets/icons/logo.png', height: 80)),
                    const SizedBox(height: 16),
                    const Text(
                      'Create account',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 28,
                        color: Colors.indigo,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 24),
                    InputField(
                      controller: _nameController,
                      hintText: 'Full name',
                      prefixIcon: Icons.account_circle,
                      type: TextInputType.name,
                      obscure: false,
                    ),
                    InputField(
                      controller: _phoneController,
                      hintText: 'Phone (optional)',
                      prefixIcon: Icons.phone,
                      type: TextInputType.phone,
                      obscure: false,
                      required: false,
                    ),
                    InputField(
                      controller: _emailController,
                      hintText: 'Email',
                      prefixIcon: Icons.email,
                      type: TextInputType.emailAddress,
                      obscure: false,
                    ),
                    InputField(
                      controller: _passwordController,
                      hintText: 'Password (min 8 characters)',
                      prefixIcon: Icons.lock,
                      type: TextInputType.visiblePassword,
                      obscure: true,
                      minLength: 8,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 8),
                      child: ElevatedButton.icon(
                        onPressed: _submitting ? null : _onSignUp,
                        icon: _submitting
                            ? const SizedBox(
                                height: 16, width: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.verified_user),
                        label: const Text('SIGN UP'),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: () => Get.back(),
                      child: const Text(
                        'Already have an account? Sign in',
                        style: TextStyle(color: Colors.red, fontSize: 16),
                      ),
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
