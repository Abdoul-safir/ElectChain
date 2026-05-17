import 'package:flutter/material.dart';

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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: TextFormField(
        obscureText: obscure,
        controller: controller,
        keyboardType: type,
        validator: validator ?? _defaultValidator,
        style: const TextStyle(fontSize: 18),
        decoration: InputDecoration(
          labelText: label,
          hintStyle: const TextStyle(fontSize: 14),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          prefixIcon: prefixIcon == null
              ? null
              : Icon(prefixIcon, color: Colors.indigo[400]),
          hintText: hintText,
        ),
      ),
    );
  }
}
