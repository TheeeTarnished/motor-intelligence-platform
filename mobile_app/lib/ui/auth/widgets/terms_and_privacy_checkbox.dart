import 'package:flutter/material.dart';

import '../auth_theme.dart';

/// Required agreement checkbox for registration. The submit button stays
/// disabled until this is checked, so registration cannot proceed without it.
class TermsAndPrivacyCheckbox extends StatelessWidget {
  const TermsAndPrivacyCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool?> onChanged;

  static void _showUnavailable(BuildContext context, String page) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Halaman $page belum tersedia pada versi ini.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    const linkStyle = TextStyle(
      fontWeight: FontWeight.w700,
      color: AuthColors.blue,
      decoration: TextDecoration.underline,
      decorationColor: AuthColors.blue,
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Checkbox(
          value: value,
          onChanged: onChanged,
          activeColor: AuthColors.green,
          checkColor: Colors.white,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.5,
                color: AuthColors.textPrimary,
              ),
              children: [
                const TextSpan(
                  text: 'Dengan mendaftar, saya menyetujui ',
                ),
                WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: GestureDetector(
                    onTap: () =>
                        _showUnavailable(context, 'Syarat & Ketentuan'),
                    child: const Text(
                      'Syarat & Ketentuan',
                      style: linkStyle,
                    ),
                  ),
                ),
                const TextSpan(text: ' yang berlaku dan '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: GestureDetector(
                    onTap: () =>
                        _showUnavailable(context, 'Kebijakan Privasi'),
                    child: const Text(
                      'Kebijakan Privasi',
                      style: linkStyle,
                    ),
                  ),
                ),
                const TextSpan(text: ' yang berlaku.'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
