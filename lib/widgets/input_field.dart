import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class InputField extends StatelessWidget {
  final String? hintText;
  final IconData? prefixIcon;
  final String? label;
  final TextInputType? type;
  final TextEditingController? controller;
  final bool obscure;
  final bool required;
  final int? minLength;
  final String? Function(String?)? validator;

  const InputField({
    super.key,
    this.hintText,
    this.prefixIcon,
    this.label,
    this.type,
    this.controller,
    this.obscure = false,
    this.required = true,
    this.minLength,
    this.validator,
  });

  String? _defaultValidator(String? value) {
    if (!required && (value == null || value.isEmpty)) return null;
    if (value == null || value.trim().isEmpty) return 'Required';
    if (minLength != null && value.length < minLength!) {
      return 'Must be at least $minLength characters';
    }
    if (type == TextInputType.emailAddress &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value.trim())) {
      return 'Enter a valid email';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: TextFormField(
        obscureText: obscure,
        controller: controller,
        keyboardType: type,
        validator: validator ?? _defaultValidator,
        style: const TextStyle(
          fontSize: 15,
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          labelText: label,
          hintText: hintText,
          prefixIcon: prefixIcon == null
              ? null
              : Icon(prefixIcon, color: AppColors.textMuted, size: 20),
        ),
      ),
    );
  }
}
