import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers/app_providers.dart';
import '../common.dart';
import 'auth_theme.dart';
import 'widgets/auth_buttons.dart';
import 'widgets/auth_text_field.dart';
import 'widgets/code_text_field.dart';
import 'widgets/password_text_field.dart';

/// "Lupa kata sandi": email first, then the emailed code plus a new password.
/// A successful reset signs the account out on every device.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail});

  final String? initialEmail;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  static final _emailPattern = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$');

  final _emailForm = GlobalKey<FormState>();
  final _resetForm = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail ?? '');
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _codeSent = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (_busy || !_emailForm.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final message = await ref
          .read(authRepositoryProvider)
          .forgotPassword(_email.text.trim());
      if (!mounted) return;
      setState(() => _codeSent = true);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    if (_busy || !_resetForm.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final message = await ref
          .read(authRepositoryProvider)
          .resetPassword(
            email: _email.text.trim(),
            code: _code.text.trim(),
            password: _password.text,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: AuthColors.green),
      );
      context.go('/login');
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _emailStep() {
    return Form(
      key: _emailForm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthTextField(
            controller: _email,
            label: 'Email',
            icon: Icons.mail_outline,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            validator: (value) => _emailPattern.hasMatch(value?.trim() ?? '')
                ? null
                : 'Masukkan email yang valid',
            onFieldSubmitted: (_) => _sendCode(),
          ),
          const SizedBox(height: 20),
          AuthPrimaryButton(
            label: 'Kirim Kode',
            loading: _busy,
            onPressed: _sendCode,
          ),
        ],
      ),
    );
  }

  Widget _resetStep() {
    return Form(
      key: _resetForm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text.rich(
            TextSpan(
              style: AuthTypography.body,
              children: [
                const TextSpan(text: 'Jika terdaftar, kode dikirim ke '),
                TextSpan(
                  text: _email.text.trim(),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AuthColors.textPrimary,
                  ),
                ),
                const TextSpan(text: '. Kode berlaku 30 menit.'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          CodeTextField(controller: _code, autofocus: true),
          const SizedBox(height: 16),
          PasswordTextField(
            controller: _password,
            label: 'Kata Sandi Baru',
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            validator: (value) => (value == null || value.length < 8)
                ? 'Kata sandi minimal 8 karakter'
                : null,
          ),
          const SizedBox(height: 16),
          PasswordTextField(
            controller: _confirm,
            label: 'Ulangi Kata Sandi Baru',
            autofillHints: const [AutofillHints.newPassword],
            validator: (value) => value == _password.text
                ? null
                : 'Konfirmasi kata sandi tidak sama',
            onFieldSubmitted: (_) => _reset(),
          ),
          const SizedBox(height: 20),
          AuthPrimaryButton(
            label: 'Simpan Kata Sandi Baru',
            loading: _busy,
            onPressed: _reset,
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: _busy ? null : () => setState(() => _codeSent = false),
              child: const Text('Belum dapat kode? Kirim ulang'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuthColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      tooltip: 'Kembali ke halaman masuk',
                      onPressed: _busy ? null : () => context.go('/login'),
                      icon: const Icon(
                        Icons.arrow_back,
                        color: AuthColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text('Lupa Kata Sandi', style: AuthTypography.headline),
                  const SizedBox(height: 8),
                  const Text(
                    'Masukkan email akun Anda. Kami kirim kode untuk membuat '
                    'kata sandi baru. Setelah diganti, akun keluar dari semua '
                    'perangkat.',
                    style: AuthTypography.body,
                  ),
                  const SizedBox(height: 24),
                  _codeSent ? _resetStep() : _emailStep(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
