import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/ui/app_colors.dart';
import '../core/ui/box_palette.dart';
import '../features/favorite/presentation/favorite_providers.dart';

/// L'écran de marque du démarrage, le temps que les données arrivent :
/// un ballon aux couleurs du favori, le nom de la box, une fine barre de
/// chargement. Rien d'animé de coûteux pour le GPU du Pi.
class SplashPage extends ConsumerWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = BoxPalette.of(context);
    final accent = ref.watch(favoriteAccentProvider) ?? AppColors.highlight;
    return ColoredBox(
      color: palette.background,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.rotate(
                  angle: -math.pi / 7,
                  child: CustomPaint(
                    key: const ValueKey('splash-ball'),
                    size: const Size(96, 60),
                    painter: _BallPainter(
                      color: accent,
                      seam: palette.background,
                    ),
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
                const SizedBox(height: 20),
                SizedBox(
                  width: 120,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      minHeight: 3,
                      color: accent,
                      backgroundColor: palette.tile,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Chargement des matchs…',
                  style: TextStyle(color: palette.muted, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      ),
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
