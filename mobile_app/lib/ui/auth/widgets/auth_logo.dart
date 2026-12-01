import 'package:flutter/material.dart';

import '../auth_theme.dart';

/// Brand mark for the auth screens: green shield with a white motorcycle
/// glyph plus the platform wordmark.
class AuthLogo extends StatelessWidget {
  const AuthLogo({super.key, this.compact = false});

  /// Renders only the shield mark (used on wide layouts with limited space).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final mark = Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: AuthColors.green,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: AuthColors.green.withValues(alpha: 0.28),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: const Icon(Icons.motorcycle, color: Colors.white, size: 28),
    );

    if (compact) return mark;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        const SizedBox(width: 12),
        const Flexible(
          child: Text(
            'Motor Intelligence',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
              color: AuthColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
