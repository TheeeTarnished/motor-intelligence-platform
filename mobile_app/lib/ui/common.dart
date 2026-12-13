import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'package:go_router/go_router.dart';

import '../data/api_client.dart';

void showError(BuildContext context, Object error, {VoidCallback? retry}) {
  // Local validation errors carry their own user-facing text.
  final message = error is StateError ? error.message : ApiClient.toApiException(error).message;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 3),
      action: retry == null
          ? null
          : SnackBarAction(label: 'Coba lagi', onPressed: retry),
    ),
  );
}

Widget loadingView({String message = 'Memuat...'}) => Center(
  child: Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const CircularProgressIndicator(),
      const SizedBox(height: 16),
      Text(message),
    ],
  ),
);

Widget errorView(Object error, VoidCallback retry) => Center(
  child: Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.cloud_off_outlined, size: 42),
        const SizedBox(height: 12),
        Text(
          ApiClient.toApiException(error).message,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: retry,
          icon: const Icon(Icons.refresh),
          label: const Text('Coba lagi'),
        ),
      ],
    ),
  ),
);

class PageScaffold extends StatelessWidget {
  const PageScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions,
    this.floatingActionButton,
    this.bottomNavigationBar,
    this.homeFallback = false,
  });

  final String title;
  final Widget body;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;

  /// Shows a back arrow to Beranda when there is no page to pop back to
  /// (e.g. the screen was opened with `go`), so the user is never stuck.
  final bool homeFallback;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(title),
      actions: actions,
      leading: homeFallback && !context.canPop()
          ? IconButton(
              tooltip: 'Kembali ke Beranda',
              icon: const Icon(Icons.arrow_back),
              onPressed: () => context.go('/home'),
            )
          : null,
    ),
    body: SafeArea(child: body),
    floatingActionButton: floatingActionButton,
    bottomNavigationBar: bottomNavigationBar,
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle!,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: context.palette.muted),
          ),
        ],
      ],
    ),
  );
}

const maxPhotoBytes = 5 * 1024 * 1024;

/// Same rules as the API (JPG/PNG/WebP detected from content, max 5 MB), checked before
/// uploading so the user gets a short message instead of reading rules up front.
String? photoProblem(Uint8List bytes, {bool checkSize = true}) {
  if (checkSize && bytes.length > maxPhotoBytes) return 'Foto terlalu besar. Pilih foto di bawah 5 MB.';
  bool startsWith(List<int> sig, [int offset = 0]) =>
      bytes.length >= offset + sig.length && List.generate(sig.length, (i) => bytes[offset + i]).join(',') == sig.join(',');
  final jpeg = startsWith([0xff, 0xd8, 0xff]);
  final png = startsWith([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  final webp = startsWith('RIFF'.codeUnits) && startsWith('WEBP'.codeUnits, 8);
  return jpeg || png || webp ? null : 'Format foto tidak didukung. Gunakan foto JPG, PNG, atau WebP.';
}

