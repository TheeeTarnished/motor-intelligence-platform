import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motor_intelligence_mobile/data/models.dart';
import 'package:motor_intelligence_mobile/providers/app_providers.dart';
import 'package:motor_intelligence_mobile/ui/common.dart';
import 'package:motor_intelligence_mobile/ui/user_avatar.dart';

final _png = Uint8List.fromList(base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFAAIBqqHg5QAAAABJRU5ErkJggg=='));

Future<CircleAvatar> _pump(WidgetTester tester, Uint8List? bytes) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [avatarProvider.overrideWith((ref) async => bytes)],
    child: const MaterialApp(home: Scaffold(body: UserAvatar())),
  ));
  await tester.pumpAndSettle();
  return tester.widget<CircleAvatar>(find.byType(CircleAvatar));
}

void main() {
  testWidgets('shows the profile photo when one exists', (tester) async {
    expect((await _pump(tester, _png)).foregroundImage, isA<MemoryImage>());
  });

  testWidgets('falls back to a person icon without a photo', (tester) async {
    expect((await _pump(tester, null)).foregroundImage, isNull);
    expect(find.byIcon(Icons.person), findsOneWidget);
  });

  test('profile parses avatarUpdatedAt', () {
    final profile = UserProfile.fromJson({'id': 'u', 'email': 'a@b.c', 'avatarUpdatedAt': '2026-12-02T01:00:00.000Z'});
    expect(profile.avatarUpdatedAt, DateTime.parse('2026-12-02T01:00:00.000Z'));
  });

  test('photo check accepts JPG/PNG/WebP and explains anything else briefly', () {
    expect(photoProblem(_png), isNull);
    expect(photoProblem(Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0])), isNull);
    expect(photoProblem(Uint8List.fromList([...'RIFF'.codeUnits, 0, 0, 0, 0, ...'WEBP'.codeUnits])), isNull);
    expect(photoProblem(Uint8List.fromList('GIF89a'.codeUnits)), contains('Format foto tidak didukung'));
    expect(photoProblem(Uint8List(maxPhotoBytes + 1)), contains('terlalu besar'));
  });

  testWidgets('validation errors show their own message in a short snackbar', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(
      builder: (context) => TextButton(onPressed: () => showError(context, StateError('Foto terlalu besar.')), child: const Text('go')),
    ))));
    await tester.tap(find.text('go'));
    await tester.pump();
    expect(find.text('Foto terlalu besar.'), findsOneWidget);
  });

  testWidgets('tapping an existing photo offers view / change / remove', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [avatarProvider.overrideWith((ref) async => _png)],
      child: MaterialApp(home: Scaffold(body: Consumer(
        builder: (context, ref, _) => InkWell(onTap: () => onProfilePhotoTap(context, ref), child: const UserAvatar()),
      ))),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(UserAvatar));
    await tester.pumpAndSettle();
    expect(find.text('Lihat foto profil'), findsOneWidget);
    expect(find.text('Ganti foto profil'), findsOneWidget);
    await tester.tap(find.text('Lihat foto profil'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
  });
}

