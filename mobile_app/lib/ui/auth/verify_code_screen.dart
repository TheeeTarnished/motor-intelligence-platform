import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/auth_repository.dart';
import '../../providers/app_providers.dart';
import '../common.dart';
import 'auth_theme.dart';
import 'widgets/auth_buttons.dart';
import 'widgets/code_text_field.dart';

/// Second sign-in step after login or register: the 6-digit code from email.
class VerifyCodeScreen extends ConsumerStatefulWidget {
  const VerifyCodeScreen({super.key, required this.challenge});

  final CodeChallenge challenge;

  @override
  ConsumerState<VerifyCodeScreen> createState() => _VerifyCodeScreenState();
}

class _VerifyCodeScreenState extends ConsumerState<VerifyCodeScreen> {
  static const _resendWait = 60;

  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  late CodeChallenge _challenge = widget.challenge;
  bool _busy = false;
  int _resendIn = _resendWait;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() {
      _resendIn = _resendWait;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_resendIn <= 1) timer.cancel();
      setState(() {
        _resendIn -= 1;
      });
    });
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(authProvider.notifier)
          .verifyCode(_challenge.challengeId, _code.text.trim());
      if (mounted) context.go('/home');
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    setState(() => _busy = true);
    try {
      final next = await ref
          .read(authProvider.notifier)
          .resendCode(_challenge.challengeId);
      if (!mounted) return;
      _challenge = next;
      _code.clear();
      _startCooldown();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kode baru sudah dikirim ke email Anda.')),
      );
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final minutes = (_challenge.expiresInSeconds / 60).round();
    return Scaffold(
      backgroundColor: AuthColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _formKey,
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
                    const SizedBox(height: 8),
                    const Icon(
                      Icons.mark_email_read_outlined,
                      size: 56,
                      color: AuthColors.green,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Cek Email Anda',
                      style: AuthTypography.headline,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text.rich(
                      TextSpan(
                        style: AuthTypography.body,
                        children: [
                          const TextSpan(
                            text: 'Kami mengirim kode 6 angka ke\n',
                          ),
                          TextSpan(
                            text: _challenge.email,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AuthColors.textPrimary,
                            ),
                          ),
                          TextSpan(
                            text: '\nKode berlaku $minutes menit. '
                                'Periksa juga folder Spam.',
                          ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    CodeTextField(
                      controller: _code,
                      autofocus: true,
                      onCompleted: (_) => _submit(),
                    ),
                    const SizedBox(height: 20),
                    AuthPrimaryButton(
                      label: 'Masuk',
                      loading: _busy,
                      onPressed: _submit,
                    ),
                    const SizedBox(height: 12),
                    Center(
                      child: TextButton(
                        onPressed: (_busy || _resendIn > 0) ? null : _resend,
                        child: Text(
                          _resendIn > 0
                              ? 'Kirim ulang kode dalam $_resendIn detik'
                              : 'Kirim ulang kode',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
