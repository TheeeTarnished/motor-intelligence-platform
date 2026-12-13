import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/api_client.dart';
import '../providers/app_providers.dart';
import 'app_theme.dart';

/// Red "Hapus Akun" button on Profil. Opens a dialog that asks for the password
/// and a confirmation, then deletes the account and calls [onDeleted].
class DeleteAccountButton extends ConsumerWidget {
  const DeleteAccountButton({super.key, required this.onDeleted});

  final VoidCallback onDeleted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final danger = context.palette.danger;
    return TextButton.icon(
      style: TextButton.styleFrom(foregroundColor: danger),
      onPressed: () async {
        final deleted = await showDialog<bool>(
          context: context,
          builder: (_) => const _DeleteAccountDialog(),
        );
        if (deleted == true && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Akun dan semua datanya sudah dihapus.')),
          );
          onDeleted();
        }
      },
      icon: const Icon(Icons.delete_forever_outlined),
      label: const Text('Hapus Akun'),
    );
  }
}

class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog();

  @override
  ConsumerState<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  final _password = TextEditingController();
  bool _understood = false;
  bool _hidden = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_password.text.isEmpty) return setState(() => _error = 'Masukkan kata sandi Anda.');
    if (!_understood) return setState(() => _error = 'Centang pernyataan bahwa data akan hilang permanen.');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authProvider.notifier).deleteAccount(_password.text);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = ApiClient.toApiException(error).message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final danger = context.palette.danger;
    return AlertDialog(
      title: const Text('Hapus akun?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Akun dan semua data Anda (motor, riwayat servis, perjalanan, diagnosis, foto profil) '
              'dihapus permanen dan tidak bisa dikembalikan.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _password,
              obscureText: _hidden,
              enabled: !_busy,
              autofillHints: const [AutofillHints.password],
              decoration: InputDecoration(
                labelText: 'Kata sandi',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: _hidden ? 'Tampilkan kata sandi' : 'Sembunyikan kata sandi',
                  icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _hidden = !_hidden),
                ),
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _understood,
              onChanged: _busy ? null : (value) => setState(() => _understood = value ?? false),
              title: const Text('Saya paham data akan hilang permanen.'),
            ),
            if (_error != null)
              Text(_error!, style: TextStyle(color: danger)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: danger, foregroundColor: Colors.white),
          onPressed: _busy ? null : _submit,
          child: Text(_busy ? 'Menghapus…' : 'Hapus Permanen'),
        ),
      ],
    );
  }
}
