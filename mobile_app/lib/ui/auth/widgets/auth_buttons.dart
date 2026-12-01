import 'package:flutter/material.dart';

import '../auth_theme.dart';

/// Full-width navy primary button with optional trailing arrow medallion and
/// built-in loading state.
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.showArrow = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final bool showArrow;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      width: double.infinity,
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AuthColors.navy,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AuthColors.navy.withValues(alpha: 0.45),
          disabledForegroundColor: Colors.white.withValues(alpha: 0.75),
          shadowColor: AuthColors.navy.withValues(alpha: 0.28),
          elevation: 6,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: AuthTypography.button,
        ),
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: Colors.white,
                ),
              )
            : Stack(
                // FilledButton lays its child out with loose constraints
                // (Align widthFactor 1.0), so without expand the stack would
                // shrink to the label width and pin the arrow next to it.
                fit: StackFit.expand,
                alignment: Alignment.center,
                children: [
                  Center(
                    child: Text(label),
                  ),
                  if (showArrow)
                    Positioned(
                      right: 6,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.arrow_forward,
                          size: 18,
                          color: AuthColors.navy,
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

/// Full-width white secondary button with a navy outline.
class AuthSecondaryButton extends StatelessWidget {
  const AuthSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AuthColors.navy,
          backgroundColor: AuthColors.surface,
          side: const BorderSide(color: AuthColors.navy, width: 1.4),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: AuthTypography.button,
        ),
        child: Text(label),
      ),
    );
  }
}
