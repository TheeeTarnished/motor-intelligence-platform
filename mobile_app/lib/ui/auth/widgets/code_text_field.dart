import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../auth_theme.dart';

/// Large single field for the 6-digit code sent by email: digits only, wide
/// spacing so the code is easy to read and type.
class CodeTextField extends StatelessWidget {
  const CodeTextField({
    super.key,
    required this.controller,
    this.onCompleted,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final ValueChanged<String>? onCompleted;
  final bool autofocus;

  static String? validate(String? value) =>
      RegExp(r'^\d{6}$').hasMatch(value?.trim() ?? '')
      ? null
      : 'Masukkan 6 angka kode dari email';

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      autofocus: autofocus,
      keyboardType: TextInputType.number,
      textAlign: TextAlign.center,
      maxLength: 6,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      validator: validate,
      onChanged: (value) {
        if (value.length == 6) onCompleted?.call(value);
      },
      style: const TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: 12,
        color: AuthColors.navy,
      ),
      decoration: authInputDecoration(label: 'Kode 6 angka').copyWith(
        counterText: '',
        hintText: '••••••',
      ),
    );
  }
}
