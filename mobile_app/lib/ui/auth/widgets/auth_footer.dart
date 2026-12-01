import 'package:flutter/material.dart';

import '../auth_theme.dart';

/// Terms & privacy footnote shown under the auth buttons. The linked pages do
/// not exist yet, so taps explain that instead of navigating nowhere.
class AuthFooter extends StatelessWidget {
  const AuthFooter({super.key, required this.prompt});

  final String prompt;

  static void _showUnavailable(BuildContext context, String page) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Halaman $page belum tersedia pada versi ini.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    const linkStyle = TextStyle(
      fontSize: 13.5,
      fontWeight: FontWeight.w700,
      color: AuthColors.green,
      decoration: TextDecoration.underline,
      decorationColor: AuthColors.green,
    );

    return Column(
      children: [
        Text(
          prompt,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: AuthColors.textSecondary),
        ),
        const SizedBox(height: 4),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            GestureDetector(
              onTap: () => _showUnavailable(context, 'Syarat & Ketentuan'),
              child: const Text('Syarat & Ketentuan', style: linkStyle),
            ),
            const Text(
              '  dan  ',
              style: TextStyle(fontSize: 13, color: AuthColors.textSecondary),
            ),
            GestureDetector(
              onTap: () => _showUnavailable(context, 'Kebijakan Privasi'),
              child: const Text('Kebijakan Privasi', style: linkStyle),
            ),
          ],
        ),
      ],
    );
  }
}
