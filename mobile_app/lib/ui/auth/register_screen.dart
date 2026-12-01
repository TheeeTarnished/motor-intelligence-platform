import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers/app_providers.dart';
import '../common.dart';
import 'auth_theme.dart';
import 'widgets/auth_buttons.dart';
import 'widgets/auth_footer.dart';
import 'widgets/auth_text_field.dart';
import 'widgets/password_text_field.dart';
import 'widgets/terms_and_privacy_checkbox.dart';

/// Registration page. Single step, no OTP and no email verification: the form
/// posts straight to the NestJS register endpoint, which creates the account
/// and signs the user in.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _agreed = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  static final _emailPattern = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$');

  String? _validateName(String? value) =>
      (value == null || value.trim().isEmpty) ? 'Nama lengkap wajib diisi' : null;

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    return _emailPattern.hasMatch(email) ? null : 'Masukkan email yang valid';
  }

  String? _validatePassword(String? value) =>
      (value == null || value.length < 8)
      ? 'Kata sandi minimal 8 karakter'
      : null;

  String? _validateConfirm(String? value) {
    if (value == null || value.isEmpty) return 'Ulangi kata sandi Anda';
    return value == _password.text ? null : 'Konfirmasi kata sandi tidak sama';
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_agreed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Centang persetujuan Syarat & Ketentuan terlebih dahulu.'),
        ),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(authProvider.notifier)
          .register(_email.text.trim(), _password.text, _name.text.trim());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pendaftaran berhasil. Selamat datang!'),
          backgroundColor: AuthColors.green,
        ),
      );
      context.go('/home');
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _backButton() {
    return Align(
      alignment: Alignment.centerLeft,
      child: IconButton(
        tooltip: 'Kembali ke halaman masuk',
        onPressed: _busy ? null : () => context.go('/login'),
        icon: const Icon(Icons.arrow_back, color: AuthColors.textPrimary),
      ),
    );
  }

  Widget _form() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthTextField(
            controller: _name,
            label: 'Nama Lengkap',
            icon: Icons.person_outline,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            validator: _validateName,
          ),
          const SizedBox(height: 16),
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
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            validator: _validatePassword,
            helperText:
                'Minimal 8 karakter, disarankan dengan kombinasi huruf dan angka',
          ),
          const SizedBox(height: 16),
          PasswordTextField(
            controller: _confirm,
            label: 'Konfirmasi Password',
            autofillHints: const [AutofillHints.newPassword],
            validator: _validateConfirm,
            onFieldSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 18),
          TermsAndPrivacyCheckbox(
            value: _agreed,
            onChanged: (value) => setState(() => _agreed = value ?? false),
          ),
          const SizedBox(height: 22),
          AuthPrimaryButton(
            label: 'Buat Akun',
            loading: _busy,
            onPressed: (_busy || !_agreed) ? null : _submit,
          ),
          const SizedBox(height: 14),
          Center(
            child: TextButton(
              onPressed: _busy ? null : () => context.go('/login'),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                minimumSize: const Size(0, 40),
              ),
              child: Text.rich(
                TextSpan(
                  style: const TextStyle(
                    fontSize: 14,
                    color: AuthColors.textSecondary,
                  ),
                  children: const [
                    TextSpan(text: 'Sudah punya akun? '),
                    TextSpan(
                      text: 'Masuk di sini',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AuthColors.blue,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          const AuthFooter(prompt: 'Dengan mendaftar, Anda menyetujui'),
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
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _backButton(),
                  const SizedBox(height: 4),
                  const Text(
                    'Daftar Akun Baru',
                    style: AuthTypography.headline,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Buat akun untuk mulai menjaga kesehatan motor Anda.',
                    style: AuthTypography.body,
                  ),
                  const SizedBox(height: 24),
                  _form(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
