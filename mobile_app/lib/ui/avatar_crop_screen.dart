import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Size of the square PNG produced for the profile photo.
const avatarOutputSize = 512;

/// Full-screen "adjust photo" step: the user pans/zooms the picture under a circular
/// frame, then "Selesai" returns a square PNG of exactly what is inside the frame.
/// "Batal" returns null.
class AvatarCropScreen extends StatefulWidget {
  const AvatarCropScreen({super.key, required this.bytes});
  final Uint8List bytes;

  @override
  State<AvatarCropScreen> createState() => _AvatarCropScreenState();
}

class _AvatarCropScreenState extends State<AvatarCropScreen> {
  final _controller = TransformationController();
  ui.Image? _image;
  Object? _error;
  bool _saving = false;
  double _viewport = 0;
  double _baseScale = 1;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  Future<void> _decode() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.bytes);
      final frame = await codec.getNextFrame();
      if (mounted) setState(() => _image = frame.image);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _image?.dispose();
    super.dispose();
  }

  /// Fits the shorter side of the image to the frame and centres it.
  void _layout(double viewport) {
    final image = _image!;
    if (viewport == _viewport) return;
    _viewport = viewport;
    _baseScale = viewport / (image.width < image.height ? image.width : image.height);
    final dx = (image.width * _baseScale - viewport) / 2;
    final dy = (image.height * _baseScale - viewport) / 2;
    _controller.value = Matrix4.translationValues(-dx, -dy, 0);
  }

  Future<void> _done() async {
    final image = _image;
    if (image == null || _viewport == 0) return;
    setState(() => _saving = true);
    // Visible frame (0,0)-(viewport,viewport) mapped back into image pixels.
    final topLeft = _controller.toScene(Offset.zero) / _baseScale;
    final bottomRight = _controller.toScene(Offset(_viewport, _viewport)) / _baseScale;
    final source = Rect.fromPoints(topLeft, bottomRight)
        .intersect(Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()));
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const size = avatarOutputSize;
    canvas.drawImageRect(
      image,
      source,
      const Rect.fromLTWH(0, 0, size + 0.0, size + 0.0),
      Paint()..filterQuality = FilterQuality.high,
    );
    final cropped = await recorder.endRecording().toImage(size, size);
    final data = await cropped.toByteData(format: ui.ImageByteFormat.png);
    cropped.dispose();
    if (!mounted) return;
    Navigator.of(context).pop(data?.buffer.asUint8List());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      automaticallyImplyLeading: false,
      centerTitle: true,
      leadingWidth: 90,
      leading: TextButton(
        onPressed: _saving ? null : () => Navigator.of(context).pop(),
        child: const Text('Batal', style: TextStyle(color: Color(0xFF7FA2FF), fontSize: 16)),
      ),
      title: const Text('Sesuaikan foto', style: TextStyle(fontWeight: FontWeight.w700)),
      actions: [
        TextButton(
          onPressed: _image == null || _saving ? null : _done,
          child: const Text('Selesai', style: TextStyle(color: Color(0xFF7FA2FF), fontSize: 16, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: 8),
      ],
    ),
    body: _error != null
        ? const Center(child: Text('Foto tidak bisa dibuka.', style: TextStyle(color: Colors.white)))
        : _image == null
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final viewport = (constraints.maxWidth < constraints.maxHeight ? constraints.maxWidth : constraints.maxHeight) - 32;
                        _layout(viewport);
                        final image = _image!;
                        return Center(
                          child: SizedBox.square(
                            dimension: viewport,
                            child: Stack(
                              children: [
                                InteractiveViewer(
                                  transformationController: _controller,
                                  constrained: false,
                                  minScale: 1,
                                  maxScale: 5,
                                  boundaryMargin: EdgeInsets.zero,
                                  child: SizedBox(
                                    width: image.width * _baseScale,
                                    height: image.height * _baseScale,
                                    child: RawImage(image: image, fit: BoxFit.fill),
                                  ),
                                ),
                                IgnorePointer(child: CustomPaint(size: Size.square(viewport), painter: _CircleFramePainter())),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(24, 8, 24, 28),
                    child: Text('Geser dan cubit (atau scroll) untuk mengatur bagian foto yang tampil.',
                        textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)),
                  ),
                ],
              ),
  );
}

/// Darkens everything outside the circle and draws a rule-of-thirds grid.
class _CircleFramePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final shade = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(rect)
      ..addOval(rect);
    canvas.drawPath(shade, Paint()..color = Colors.black.withValues(alpha: 0.6));
    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.5)
      ..strokeWidth = 0.8;
    for (final f in [1 / 3, 2 / 3]) {
      canvas.drawLine(Offset(size.width * f, 0), Offset(size.width * f, size.height), grid);
      canvas.drawLine(Offset(0, size.height * f), Offset(size.width, size.height * f), grid);
    }
    canvas.drawOval(rect, Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
