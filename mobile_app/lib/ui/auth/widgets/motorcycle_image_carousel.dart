import 'dart:async';

import 'package:flutter/material.dart';

import '../auth_theme.dart';

/// Asset list for the auth carousel. Add or remove entries here only; the
/// widget picks up the change without any structural edit.
const List<String> motorcycleCarouselAssets = <String>[
  'assets/images/motorcycles/motorcycle_01.png',
  'assets/images/motorcycles/motorcycle_02.png',
  'assets/images/motorcycles/motorcycle_03.png',
  'assets/images/motorcycles/motorcycle_04.png',
];

/// Auto-advancing motorcycle illustration carousel.
///
/// * changes image every [autoPlayInterval] (default 4 seconds)
/// * smooth page transition, manual swipe supported
/// * swiping restarts the auto-play timer
/// * timer is cancelled in [dispose] so no timer leaks
/// * [BoxFit.contain] keeps the illustration uncropped, with an error
///   fallback when an asset fails to load
class MotorcycleImageCarousel extends StatefulWidget {
  const MotorcycleImageCarousel({
    super.key,
    this.images = motorcycleCarouselAssets,
    this.autoPlayInterval = const Duration(seconds: 4),
    this.height = 260,
  });

  final List<String> images;
  final Duration autoPlayInterval;
  final double height;

  @override
  State<MotorcycleImageCarousel> createState() =>
      _MotorcycleImageCarouselState();
}

class _MotorcycleImageCarouselState extends State<MotorcycleImageCarousel> {
  late final PageController _controller;
  Timer? _timer;
  int _index = 0;

  bool get _autoplayable => widget.images.length > 1;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    if (!_autoplayable || !mounted) return;
    _timer = Timer.periodic(widget.autoPlayInterval, (_) => _advance());
  }

  void _advance() {
    if (!mounted || !_controller.hasClients || widget.images.length < 2) {
      return;
    }
    final next = (_index + 1) % widget.images.length;
    _controller.animateToPage(
      next,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  }

  void _onPageChanged(int page) {
    setState(() => _index = page);
    // Manual swipe or programmatic change: restart the auto-play countdown.
    _startTimer();
  }

  Widget _image(String asset) {
    return Image.asset(
      asset,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) => const _CarouselFallback(),
      frameBuilder: (context, child, frame, wasSyncLoaded) {
        if (wasSyncLoaded) return child;
        return AnimatedOpacity(
          opacity: frame == null ? 0 : 1,
          duration: const Duration(milliseconds: 250),
          child: child,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.images.isEmpty) return const _CarouselFallback();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: widget.height,
          width: double.infinity,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.images.length,
            onPageChanged: _onPageChanged,
            itemBuilder: (context, page) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: _image(widget.images[page]),
            ),
          ),
        ),
        if (_autoplayable) ...[
          const SizedBox(height: 10),
          _Dots(count: widget.images.length, activeIndex: _index),
        ],
      ],
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.activeIndex});

  final int count;
  final int activeIndex;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (i) {
        final active = i == activeIndex;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: active ? 22 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: active ? AuthColors.green : AuthColors.border,
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    );
  }
}

class _CarouselFallback extends StatelessWidget {
  const _CarouselFallback();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.motorcycle_outlined,
            size: 72,
            color: AuthColors.navy.withValues(alpha: 0.55),
          ),
          const SizedBox(height: 10),
          const Text(
            'Gambar motor tidak tersedia',
            style: TextStyle(fontSize: 13, color: AuthColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
