import 'package:flutter/material.dart';

/// The website's grid: fine lines every 32 points, fading out towards the bottom.
class GridTexture extends StatelessWidget {
  const GridTexture({super.key, this.color = const Color(0x0DFFFFFF)});
  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, Color(0x00FFFFFF)],
          ).createShader(r),
          child: CustomPaint(painter: _Grid(color), size: Size.infinite),
        ),
      );
}

class _Grid extends CustomPainter {
  _Grid(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (double x = 0; x <= size.width; x += 32) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (double y = 0; y <= size.height; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_Grid old) => old.color != color;
}
