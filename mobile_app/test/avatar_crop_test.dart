import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motor_intelligence_mobile/ui/avatar_crop_screen.dart';

Future<Uint8List> _testImage(int w, int h) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(Rect.fromLTWH(0, 0, w / 2, h.toDouble()), Paint()..color = const Color(0xFFFF0000));
  canvas.drawRect(Rect.fromLTWH(w / 2, 0, w / 2, h.toDouble()), Paint()..color = const Color(0xFF0000FF));
  final image = await recorder.endRecording().toImage(w, h);
  return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
}

void main() {
  testWidgets('Selesai returns a square PNG of the framed area; Batal returns null', (tester) async {
    final source = await tester.runAsync(() => _testImage(800, 400));
    Uint8List? result;
    var popped = false;
    await tester.pumpWidget(MaterialApp(home: Builder(
      builder: (context) => TextButton(
        onPressed: () async {
          result = await Navigator.of(context).push<Uint8List>(MaterialPageRoute(builder: (_) => AvatarCropScreen(bytes: source!)));
          popped = true;
        },
        child: const Text('open'),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    expect(find.text('Sesuaikan foto'), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('Selesai'));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();
    expect(popped, isTrue);
    expect(result, isNotNull);
    final decoded = await tester.runAsync(() async => (await (await ui.instantiateImageCodec(result!)).getNextFrame()).image);
    expect(decoded!.width, avatarOutputSize);
    expect(decoded.height, avatarOutputSize);

    popped = false;
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(popped, isTrue);
    expect(result, isNull);
  });
}
