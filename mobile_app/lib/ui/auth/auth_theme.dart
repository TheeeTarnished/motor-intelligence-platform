import 'package:flutter/material.dart';

/// Design tokens for the authentication flow, aligned with the approved
/// reference design (navy/blue/green on off-white).
class AuthColors {
  const AuthColors._();

  static const navy = Color(0xFF102B55);
  static const blue = Color(0xFF1455C0);
  static const green = Color(0xFF25875B);
  static const background = Color(0xFFF7F9FC);
  static const surface = Color(0xFFFFFFFF);
  static const textPrimary = Color(0xFF172033);
  static const textSecondary = Color(0xFF697586);
  static const border = Color(0xFFE5E9F0);
}

/// Typography used across login and register screens.
class AuthTypography {
  const AuthTypography._();

  static const display = TextStyle(
    fontSize: 30,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    color: AuthColors.textPrimary,
  );

  static const headline = TextStyle(
    fontSize: 26,
    height: 1.25,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    color: AuthColors.navy,
  );

  static const subtitle = TextStyle(
    fontSize: 21,
    height: 1.3,
    fontWeight: FontWeight.w700,
    color: AuthColors.blue,
  );

  static const body = TextStyle(
    fontSize: 15,
    height: 1.55,
    color: AuthColors.textSecondary,
  );

  static const label = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.2,
    color: AuthColors.textSecondary,
  );

  static const button = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.2,
  );

  static const link = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AuthColors.blue,
  );
}

/// Shared input decoration so login and register fields look identical.
InputDecoration authInputDecoration({
  required String label,
  IconData? prefixIcon,
  Widget? suffixIcon,
  String? helperText,
}) {
  return InputDecoration(
    labelText: label,
    floatingLabelBehavior: FloatingLabelBehavior.always,
    helperText: helperText,
    helperMaxLines: 2,
    prefixIcon: prefixIcon == null
        ? null
        : Icon(prefixIcon, size: 22, color: AuthColors.textSecondary),
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: AuthColors.surface,
    labelStyle: const TextStyle(color: AuthColors.textSecondary),
    helperStyle: const TextStyle(fontSize: 12, color: AuthColors.textSecondary),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AuthColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AuthColors.blue, width: 1.4),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Colors.redAccent),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Colors.redAccent, width: 1.4),
    ),
  );
}
