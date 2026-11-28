import 'package:flutter/material.dart';

import 'box_palette.dart';

/// Le cadre des pages « Vision » (Journée, Classement) : un fond doux,
/// teinté aux couleurs du favori, et une grande carte translucide.
///
/// Pas de `BackdropFilter` (flou de verre) : il coûte cher au GPU du Pi.
/// Une carte simplement translucide donne presque le même effet.
class VisionPage extends StatelessWidget {
  const VisionPage({
    super.key,
    required this.title,
    required this.child,
    this.accent,
  });

  final String title;
  final Widget child;

  /// Couleur du favori, pour la teinte du coin en haut à gauche.
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = this.accent ?? const Color(0xFF8E8E93);

    return ColoredBox(
      color: palette.background,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(-0.9, -1),
            radius: 1.1,
            colors: [
              accent.withValues(alpha: isDark ? 0.32 : 0.22),
              accent.withValues(alpha: 0),
            ],
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(1, 1),
              radius: 1.1,
              colors: [
                const Color(0xFF3B6FD8).withValues(alpha: isDark ? 0.22 : 0.16),
                const Color(0x003B6FD8),
              ],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 26),
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              decoration: BoxDecoration(
                color: palette.card,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: palette.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    title.toUpperCase(),
                    style: TextStyle(
                      color: palette.muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(child: child),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
