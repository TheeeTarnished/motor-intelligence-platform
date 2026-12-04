import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import 'avatar_crop_screen.dart';
import 'common.dart';

/// Circle with the signed-in user's profile photo, or a person icon when there is none.
class UserAvatar extends ConsumerWidget {
  const UserAvatar({super.key, this.radius = 24, this.background = const Color(0xFFE8EEFB), this.iconColor = const Color(0xFF0B3FB8)});
  final double radius;
  final Color background;
  final Color iconColor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(avatarProvider).whenOrNull(data: (value) => value);
    return CircleAvatar(
      radius: radius,
      backgroundColor: background,
      foregroundImage: bytes == null ? null : MemoryImage(bytes),
      child: Icon(Icons.person, size: radius * 1.1, color: iconColor),
    );
  }
}

/// Picks an image file, uploads it as the profile photo, and refreshes every avatar on screen.
Future<void> changeProfilePhoto(BuildContext context, WidgetRef ref) async {
  final files = await FilePicker.pickFiles(
    dialogTitle: 'Pilih foto profil',
    type: FileType.image,
  );
  if (files.isEmpty) return;
  final original = await files.first.readAsBytes();
  if (!context.mounted) return;
  // The crop step always produces a small PNG, so only the format matters here.
  final problem = photoProblem(original, checkSize: false);
  if (problem != null) {
    showError(context, StateError(problem));
    return;
  }
  final cropped = await Navigator.of(context).push<Uint8List>(
    MaterialPageRoute(fullscreenDialog: true, builder: (_) => AvatarCropScreen(bytes: original)),
  );
  if (cropped == null || !context.mounted) return;
  try {
    await ref.read(motorRepositoryProvider).uploadAvatar(cropped, 'avatar.png');
    ref.invalidate(avatarProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Foto profil diperbarui.')));
    }
  } catch (error) {
    if (context.mounted) showError(context, error);
  }
}

Future<void> removeProfilePhoto(BuildContext context, WidgetRef ref) async {
  try {
    await ref.read(motorRepositoryProvider).deleteAvatar();
    ref.invalidate(avatarProvider);
  } catch (error) {
    if (context.mounted) showError(context, error);
  }
}

/// Tapping the profile photo: with no photo, go straight to picking one;
/// with a photo, offer to view, change, or remove it.
Future<void> onProfilePhotoTap(BuildContext context, WidgetRef ref) async {
  final bytes = ref.read(avatarProvider).whenOrNull(data: (value) => value);
  if (bytes == null) {
    await changeProfilePhoto(context, ref);
    return;
  }
  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.visibility_outlined),
            title: const Text('Lihat foto profil'),
            onTap: () => Navigator.pop(sheetContext, 'view'),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Ganti foto profil'),
            onTap: () => Navigator.pop(sheetContext, 'change'),
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
            title: const Text('Hapus foto profil', style: TextStyle(color: Colors.redAccent)),
            onTap: () => Navigator.pop(sheetContext, 'remove'),
          ),
        ],
      ),
    ),
  );
  if (!context.mounted) return;
  switch (choice) {
    case 'view':
      await showDialog<void>(
        context: context,
        barrierColor: Colors.black87,
        builder: (dialogContext) => GestureDetector(
          onTap: () => Navigator.pop(dialogContext),
          child: Center(child: InteractiveViewer(child: Image.memory(bytes, fit: BoxFit.contain))),
        ),
      );
    case 'change':
      await changeProfilePhoto(context, ref);
    case 'remove':
      await removeProfilePhoto(context, ref);
  }
}

