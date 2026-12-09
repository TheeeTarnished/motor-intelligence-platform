import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers/app_providers.dart';
import '../common.dart';
import 'auth_theme.dart';
import 'widgets/auth_buttons.dart';
import 'widgets/auth_footer.dart';
import 'widgets/auth_header.dart';
import 'widgets/auth_text_field.dart';
import 'widgets/motorcycle_image_carousel.dart';
import 'widgets/password_text_field.dart';

/// Login page: brand hero with the motorcycle carousel plus the sign-in form.
/// On wide (desktop/web) screens the hero and the form sit side by side.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  static final _emailPattern = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$');

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    return _emailPattern.hasMatch(email) ? null : 'Masukkan email yang valid';
  }

  String? _validatePassword(String? value) =>
      (value == null || value.length < 8)
      ? 'Kata sandi minimal 8 karakter'
      : null;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final challenge = await ref
          .read(authProvider.notifier)
          .login(_email.text.trim(), _password.text);
      if (mounted) context.go('/verify-code', extra: challenge);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Shared demo account: the API signs it in without an email code
  /// (only while the backend allows demo sign-in, i.e. outside production).
  Future<void> _loginDemo() async {
    setState(() => _busy = true);
    try {
      await ref.read(authProvider.notifier).demo();
      if (mounted) context.go('/home');
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _hero(BuildContext context, {required double carouselHeight}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AuthHeader(),
        const SizedBox(height: 28),
        const Text('Jaga Motor Anda', style: AuthTypography.display),
        const SizedBox(height: 6),
        const Text('Tetap Sehat & Aman', style: AuthTypography.subtitle),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: const Text(
            'Pantau kondisi komponen, dapatkan rekomendasi tepat, '
            'dan hindari kerusakan sebelum terjadi.',
            style: AuthTypography.body,
          ),
        ),
        const SizedBox(height: 20),
        MotorcycleImageCarousel(height: carouselHeight),
      ],
    );
  }

  Widget _form() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthTextField(
            controller: _email,
            label: 'Email',
            icon: Icons.mail_outline,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            validator: _validateEmail,
          ),
          const SizedBox(height: 16),
          PasswordTextField(
            controller: _password,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            validator: _validatePassword,
            onFieldSubmitted: (_) => _submit(),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _busy
                  ? null
                  : () => context.go(
                      '/forgot-password',
                      extra: _email.text.trim(),
                    ),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                minimumSize: const Size(0, 40),
              ),
              child: const Text('Lupa kata sandi?'),
            ),
          ),
          const SizedBox(height: 8),
          AuthPrimaryButton(
            label: 'Masuk',
            loading: _busy,
            onPressed: _submit,
          ),
          const SizedBox(height: 12),
          AuthSecondaryButton(
            label: 'Daftar Akun Baru',
            onPressed: _busy ? null : () => context.go('/register'),
          ),
          const SizedBox(height: 6),
          Center(
            child: TextButton(
              onPressed: _busy ? null : _loginDemo,
              style: TextButton.styleFrom(
                foregroundColor: AuthColors.textSecondary,
                visualDensity: VisualDensity.compact,
                minimumSize: const Size(0, 40),
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: const Text('Masuk Cepat (Akun Demo)'),
            ),
          ),
          const SizedBox(height: 10),
          const AuthFooter(prompt: 'Dengan melanjutkan, Anda menyetujui'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuthColors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 900;
            if (wide) {
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(48, 32, 48, 40),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _hero(context, carouselHeight: 320),
                        ),
                        const SizedBox(width: 56),
                        SizedBox(
                          width: 440,
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.all(28),
                              decoration: BoxDecoration(
                                color: AuthColors.surface,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: AuthColors.border),
                                boxShadow: [
                                  BoxShadow(
                                    color: AuthColors.navy.withValues(
                                      alpha: 0.06,
                                    ),
                                    blurRadius: 24,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
                              child: _form(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _hero(context, carouselHeight: 230),
                  const SizedBox(height: 26),
                  _form(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
