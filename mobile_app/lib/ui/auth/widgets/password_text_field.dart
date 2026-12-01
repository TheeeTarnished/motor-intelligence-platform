import 'package:flutter/material.dart';

import '../auth_theme.dart';

/// Password field with a show/hide toggle, styled like [AuthTextField].
class PasswordTextField extends StatefulWidget {
  const PasswordTextField({
    super.key,
    required this.controller,
    this.label = 'Kata Sandi',
    this.textInputAction,
    this.validator,
    this.helperText,
    this.autofillHints,
    this.onFieldSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final TextInputAction? textInputAction;
  final String? Function(String?)? validator;
  final String? helperText;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onFieldSubmitted;

  @override
  State<PasswordTextField> createState() => _PasswordTextFieldState();
}

class _PasswordTextFieldState extends State<PasswordTextField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _hidden,
      textInputAction: widget.textInputAction,
      validator: widget.validator,
      autofillHints: widget.autofillHints,
      onFieldSubmitted: widget.onFieldSubmitted,
      style: const TextStyle(color: AuthColors.textPrimary, fontSize: 15),
      decoration: authInputDecoration(
        label: widget.label,
        prefixIcon: Icons.lock_outline,
        helperText: widget.helperText,
        suffixIcon: IconButton(
          tooltip: _hidden ? 'Tampilkan kata sandi' : 'Sembunyikan kata sandi',
          onPressed: () => setState(() => _hidden = !_hidden),
          icon: Icon(
            _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            size: 22,
            color: AuthColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
