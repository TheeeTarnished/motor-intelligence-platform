import 'package:flutter/material.dart';

import 'auth_logo.dart';

/// Top bar of the auth screens: brand mark on the left, optional trailing
/// widget (e.g. a language selector) on the right.
class AuthHeader extends StatelessWidget {
  const AuthHeader({super.key, this.trailing});

  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const AuthLogo(),
        const Spacer(),
        ?trailing,
      ],
    );
  }
}
