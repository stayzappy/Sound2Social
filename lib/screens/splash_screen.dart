import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:ui' as ui;

class SplashScreen extends StatefulWidget {
  final Future<void> initializationFuture;
  final VoidCallback onFinish;
  const SplashScreen({Key? key, required this.initializationFuture, required this.onFinish}) : super(key: key);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Color? _sampledPurple;

  @override
  void initState() {
    super.initState();
    _sampleIconColor();
    _startLoading();
  }

  void _startLoading() async {
    await Future.wait([
      widget.initializationFuture,
      Future.delayed(const Duration(seconds: 3)),
    ]);
    widget.onFinish();
  }

  Future<void> _sampleIconColor() async {
    final ByteData data = await rootBundle.load('assets/icons/launcher_icon.png');
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (byteData != null) {
      final int width = image.width;
      final int height = image.height;
      final int x = width ~/ 2;
      final int y = height ~/ 2;
      final int pixelIndex = (y * width + x) * 4;
      final Uint8List rgba = byteData.buffer.asUint8List(pixelIndex, 4);
      setState(() {
        _sampledPurple = Color.fromARGB(255, rgba[0], rgba[1], rgba[2]);
      });
    } else {
      setState(() {
        _sampledPurple = Colors.deepPurple;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset('assets/icons/launcher_icon.png', width: 120, height: 120),
            const SizedBox(height: 24),
            const Text(
              'Capture Any Sound. Share Every Vibe.',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            AnimatedDots(
              color: _sampledPurple ?? Colors.deepPurple,
              count: 5,
            ),
          ],
        ),
      ),
    );
  }
}

class AnimatedDots extends StatefulWidget {
  final Color color;
  final int count;
  const AnimatedDots({Key? key, required this.color, this.count = 5}) : super(key: key);

  @override
  State<AnimatedDots> createState() => _AnimatedDotsState();
}

class _AnimatedDotsState extends State<AnimatedDots> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 24,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(widget.count, (i) {
          return AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final t = (_controller.value * widget.count);
              final active = (t.floor() % widget.count) == i;
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: active ? widget.color : widget.color.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
              );
            },
          );
        }),
      ),
    );
  }
} 