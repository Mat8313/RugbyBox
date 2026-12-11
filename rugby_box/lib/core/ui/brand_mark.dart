import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'box_palette.dart';

/// Le ballon aux couleurs du favori et le nom de la box : la marque, sur
/// l'écran de démarrage et l'accueil du premier démarrage.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Transform.rotate(
          angle: -math.pi / 7,
          child: CustomPaint(
            key: const ValueKey('splash-ball'),
            size: const Size(96, 60),
            painter: _BallPainter(color: accent, seam: palette.background),
          ),
        ),
        const SizedBox(height: 22),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Rugby',
                style: TextStyle(color: palette.foreground),
              ),
              TextSpan(
                text: 'Box',
                style: TextStyle(color: accent),
              ),
            ],
          ),
          style: const TextStyle(
            fontSize: 44,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.2,
          ),
        ),
      ],
    );
  }
}

/// Un ballon ovale, vu de côté, avec sa couture et ses points.
class _BallPainter extends CustomPainter {
  const _BallPainter({required this.color, required this.seam});

  final Color color;
  final Color seam;

  @override
  void paint(Canvas canvas, Size size) {
    final ball = Offset.zero & size;
    canvas.drawOval(ball, Paint()..color = color);

    final stroke = Paint()
      ..color = seam
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final center = ball.center;
    final seamHalf = size.width * 0.22;
    canvas.drawLine(
      center.translate(-seamHalf, 0),
      center.translate(seamHalf, 0),
      stroke,
    );
    for (var i = -2; i <= 2; i++) {
      final x = center.dx + i * seamHalf / 2.5;
      canvas.drawLine(
        Offset(x, center.dy - 5),
        Offset(x, center.dy + 5),
        stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_BallPainter old) =>
      old.color != color || old.seam != seam;
}
