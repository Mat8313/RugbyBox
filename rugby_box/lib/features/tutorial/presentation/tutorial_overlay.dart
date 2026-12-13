import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/app_colors.dart';
import '../../favorite/presentation/favorite_providers.dart';
import '../domain/tutorial_script.dart';
import 'tutorial_anchor.dart';
import 'tutorial_notifier.dart';

/// Au-dessus de toutes les pages : la visite guidée, façon didacticiel de
/// jeu mobile. Rien hors visite.
///
/// L'écran s'éteint sauf la cible, une main animée montre le geste
/// (appuyer, glisser, garder le doigt appuyé), et une bulle dit en une
/// phrase ce qu'on découvre. Chaque geste réussi fait apparaître une coche.
/// Hors de la cible, les appuis sont bloqués ; les gestes qui se font
/// n'importe où (glisser, appui long) ne bloquent rien.
///
/// Hors visite, rien ne tourne : les minuteurs et les animations ne vivent
/// que dans [_ActiveOverlay].
class TutorialOverlay extends ConsumerWidget {
  const TutorialOverlay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(tutorialProvider.select((run) => run != null))
      ? const _ActiveOverlay()
      : const SizedBox.shrink();
}

class _ActiveOverlay extends ConsumerStatefulWidget {
  const _ActiveOverlay();

  @override
  ConsumerState<_ActiveOverlay> createState() => _TutorialOverlayState();
}

class _TutorialOverlayState extends ConsumerState<_ActiveOverlay>
    with TickerProviderStateMixin {
  /// La cible suit les animations (glissements, défilement) : relue
  /// quelques fois par seconde.
  Timer? _timer;
  Rect? _hole;
  Rect? _buttonRect;
  TutorialStep? _scrolledFor;
  final _buttonKey = GlobalKey();

  /// L'anneau autour de la cible.
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  /// Le geste de la main, en boucle.
  late final _hand = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  /// La coche d'un geste réussi, là où il a été fait.
  late final _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );
  Offset? _burstAt;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
      const Duration(milliseconds: 120),
      (_) => _locate(),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulse.dispose();
    _hand.dispose();
    _burst.dispose();
    super.dispose();
  }

  void _locate() {
    if (!mounted) return;
    final step = ref.read(tutorialStepProvider);
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final bounds = Offset.zero & box.size;
    Rect? hole;
    if (step?.target case final target?) {
      final found = TutorialAnchor.find(target, box);
      if (found != null) {
        // Hors de l'écran : pas encore de trou, on la fait venir.
        if (found.rect.overlaps(bounds)) hole = found.rect;
        if (_scrolledFor != step &&
            (found.rect.bottom > bounds.bottom || found.rect.top < 0)) {
          _scrolledFor = step;
          // Seulement une liste verticale : `Scrollable.ensureVisible`
          // ferait aussi glisser le carrousel (un `PageView` horizontal).
          final scrollable = Scrollable.maybeOf(
            found.context,
            axis: Axis.vertical,
          );
          final target = found.context.findRenderObject();
          if (scrollable != null && target != null) {
            scrollable.position.ensureVisible(
              target,
              alignment: 0.5,
              duration: const Duration(milliseconds: 300),
            );
          }
        }
      }
    }
    Rect? button;
    if (_buttonKey.currentContext?.findRenderObject() case final RenderBox b
        when b.attached && b.hasSize) {
      button = box.globalToLocal(b.localToGlobal(Offset.zero)) & b.size;
    }
    if (hole != _hole || button != _buttonRect) {
      setState(() {
        _hole = hole;
        _buttonRect = button;
      });
    }
  }

  /// Un geste réussi : une coche là où il a été fait.
  void _celebrate() {
    final size = context.size ?? Size.zero;
    _burstAt = switch (_hole) {
      final hole? when !_coversScreen(hole, size) => hole.center,
      _ => size.center(Offset.zero),
    };
    _burst.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final step = ref.watch(tutorialStepProvider);
    if (step == null) return const SizedBox.shrink();
    final notifier = ref.read(tutorialProvider.notifier);
    final accent = ref.watch(favoriteAccentProvider) ?? AppColors.highlight;
    final index = ref.watch(tutorialProvider.select((run) => run?.step ?? 0));

    ref.listen(tutorialProvider.select((run) => run?.step), (previous, next) {
      if (previous != null && next != null && next > previous) _celebrate();
    });

    // Au-dessus du `Navigator`, hors de tout `Material` : sans lui, les
    // textes seraient soulignés de jaune.
    return Material(
      type: MaterialType.transparency,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;

          if (step.night) return _night(step, notifier);

          final hole = step.target == null ? null : _hole?.inflate(6);
          // Un bouton dans la bulle : seul lui se touche (la cible n'est
          // que montrée, comme « Remise à zéro »).
          final blocking =
              step.dim &&
              (step.button != null || hole != null || step.target == null);
          final opening = step.button != null ? null : hole;

          return Stack(
            children: [
              if (step.dim || hole != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _pulse,
                      builder: (_, _) => CustomPaint(
                        painter: _SpotlightPainter(
                          dim: step.dim,
                          hole: hole,
                          accent: accent,
                          pulse: _pulse.value,
                        ),
                      ),
                    ),
                  ),
                ),
              if (blocking) ..._blockers(size, opening),
              _placeBubble(
                size,
                hole,
                step,
                _Bubble(
                  key: ValueKey('tutorial-bubble-$index'),
                  step: step,
                  accent: accent,
                  buttonKey: _buttonKey,
                  onButton: () => pressTutorialButton(ref),
                  onSkip: notifier.stop,
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_hand, _burst]),
                    builder: (_, _) => CustomPaint(
                      painter: _BurstPainter(
                        at: _burstAt,
                        t: _burst.isAnimating ? _burst.value : 1,
                      ),
                    ),
                  ),
                ),
              ),
              ..._hands(size, step, hole),
            ],
          );
        },
      ),
    );
  }

  /// L'écran « éteint » : tout noir, une phrase en sourdine, et la main
  /// qui montre où toucher.
  Widget _night(TutorialStep step, TutorialNotifier notifier) {
    return GestureDetector(
      key: const ValueKey('tutorial-night'),
      behavior: HitTestBehavior.opaque,
      onTap: () => notifier.report(TutorialAction.screenWoken),
      child: ColoredBox(
        color: Colors.black,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final center = constraints.biggest.center(Offset.zero);
            return Stack(
              children: [
                Positioned(
                  left: 24,
                  right: 24,
                  top: center.dy - 110,
                  child: Text(
                    step.text,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF8E8E93),
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                ),
                ..._tapHand(center + const Offset(0, 30), dim: true),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Une cible qui prend presque tout l'écran (une page) : la main va au
  /// milieu. Haute mais étroite (une carte du multiplex), ce n'en est pas une.
  static bool _coversScreen(Rect rect, Size size) =>
      rect.width > size.width * 0.6 && rect.height > size.height * 0.6;

  /// La main du geste attendu.
  List<Widget> _hands(Size size, TutorialStep step, Rect? hole) {
    switch (step.gesture) {
      case TutorialGesture.none:
        return const [];
      case TutorialGesture.swipe:
        return [_swipeHand(size)];
      case TutorialGesture.longPress:
        // Dans le tiers haut : la bulle est en bas.
        return _longPressHand(Offset(size.width / 2, size.height * 0.3));
      case TutorialGesture.tap:
        final target = step.button != null ? _buttonRect : hole;
        if (target == null) return const [];
        // Une page entière : au milieu de l'écran.
        if (_coversScreen(target, size)) {
          return _tapHand(size.center(Offset.zero));
        }
        // Le doigt sur le bas de la cible : la main pend en dessous et
        // laisse lire le libellé. Collée au bas de l'écran, la main
        // sortirait : elle vient alors d'en haut, tête en bas.
        final nudge = math.min(14.0, target.height * 0.3);
        final flip =
            step.button == null &&
            target.center.dy + nudge + _HandIcon.size * 0.85 > size.height;
        return _tapHand(
          target.center + Offset(0, flip ? -nudge : nudge),
          flip: flip,
        );
    }
  }

  /// Appuyer : la main descend, la pointe du doigt pousse une onde.
  List<Widget> _tapHand(Offset point, {bool dim = false, bool flip = false}) {
    return [
      Positioned.fill(
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: _hand,
            builder: (_, _) {
              final t = _hand.value;
              // Appui entre 30 % et 50 % de la boucle.
              final press = math.sin(
                ((t - 0.3) / 0.2).clamp(0.0, 1.0) * math.pi,
              );
              final ripple = ((t - 0.4) / 0.5).clamp(0.0, 1.0);
              return CustomPaint(
                painter: _RipplePainter(point: point, t: ripple),
                child: Stack(
                  children: [
                    _HandIcon(
                      tip:
                          point + Offset(6, (14 - 8 * press) * (flip ? -1 : 1)),
                      scale: 1 - 0.08 * press,
                      opacity: dim ? 0.6 : 1,
                      flip: flip,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    ];
  }

  /// Glisser : la main traverse l'écran de droite à gauche, avec une
  /// traînée.
  Widget _swipeHand(Size size) {
    final y = size.height * 0.58;
    final from = Offset(size.width * 0.78, y);
    final to = Offset(size.width * 0.22, y);
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _hand,
          builder: (_, _) {
            final t = _hand.value;
            final move = Curves.easeInOut.transform(
              ((t - 0.15) / 0.6).clamp(0.0, 1.0),
            );
            final opacity = t < 0.1
                ? t / 0.1
                : t > 0.85
                ? (1 - (t - 0.85) / 0.15)
                : 1.0;
            final tip = Offset.lerp(from, to, move)!;
            return CustomPaint(
              painter: _TrailPainter(from: from, to: tip, opacity: opacity),
              child: Stack(
                children: [_HandIcon(tip: tip, scale: 1, opacity: opacity)],
              ),
            );
          },
        ),
      ),
    );
  }

  /// Garder le doigt appuyé : la main reste posée, un anneau se remplit.
  List<Widget> _longPressHand(Offset point) {
    return [
      Positioned.fill(
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: _hand,
            builder: (_, _) {
              final t = _hand.value;
              final fill = ((t - 0.1) / 0.7).clamp(0.0, 1.0);
              return CustomPaint(
                painter: _HoldPainter(point: point, t: fill),
                child: Stack(
                  children: [
                    _HandIcon(
                      tip: point + const Offset(6, 6),
                      scale: t > 0.1 && t < 0.85 ? 0.94 : 1,
                      opacity: 1,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    ];
  }

  /// Quatre rectangles qui absorbent les appuis autour du trou (tout
  /// l'écran sans trou).
  List<Widget> _blockers(Size size, Rect? hole) {
    Widget block(Rect rect) => Positioned.fromRect(
      rect: rect,
      child: const AbsorbPointer(child: SizedBox.expand()),
    );
    if (hole == null) return [block(Offset.zero & size)];
    final h = hole.intersect(Offset.zero & size);
    return [
      block(Rect.fromLTRB(0, 0, size.width, h.top)),
      block(Rect.fromLTRB(0, h.bottom, size.width, size.height)),
      block(Rect.fromLTRB(0, h.top, h.left, h.bottom)),
      block(Rect.fromLTRB(h.right, h.top, size.width, h.bottom)),
    ];
  }

  /// La bulle au bord opposé à la cible : elle ne cache ni la cible ni ce
  /// qui s'ouvre à côté (le contenu sous un onglet).
  Widget _placeBubble(Size size, Rect? hole, TutorialStep step, Widget bubble) {
    final width = math.min(420.0, size.width - 24);
    final left = (size.width - width) / 2;
    final bool atBottom;
    if (hole == null || _coversScreen(hole, size)) {
      // Rien de précis visé : en bas, sauf pendant l'animation d'essai
      // (en haut, pour la laisser voir) et pour glisser (la main passe au
      // milieu, la bulle au-dessus).
      atBottom =
          step.waitFor != TutorialAction.celebrationDone &&
          step.gesture != TutorialGesture.swipe;
    } else {
      final center = hole.center.dy / size.height;
      atBottom =
          center < 0.4 ||
          (center <= 0.6 && hole.top < size.height - hole.bottom);
    }
    return Positioned(
      left: left,
      width: width,
      top: atBottom ? null : 16,
      // Avec un bouton, de la place dessous pour la main qui le montre.
      bottom: atBottom ? (step.button != null ? 64 : 22) : null,
      child: bubble,
    );
  }
}

/// La bulle : un ballon en avatar (le « coach »), une phrase, le bouton de
/// l'étape s'il y en a un, et « Passer » en petit. Elle arrive en rebondissant.
class _Bubble extends StatelessWidget {
  const _Bubble({
    super.key,
    required this.step,
    required this.accent,
    required this.buttonKey,
    required this.onButton,
    required this.onSkip,
  });

  final TutorialStep step;
  final Color accent;
  final GlobalKey buttonKey;
  final VoidCallback onButton;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 550),
      curve: Curves.elasticOut,
      builder: (context, v, child) => Opacity(
        opacity: (v * 2).clamp(0.0, 1.0),
        child: Transform.scale(scale: 0.7 + 0.3 * v, child: child),
      ),
      child: DecoratedBox(
        key: const ValueKey('tutorial-bubble'),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [
            BoxShadow(
              color: Color(0x99000000),
              blurRadius: 24,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Coach(accent: accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 6, right: 4),
                      child: Text(
                        step.text,
                        style: const TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontSize: 19,
                          height: 1.25,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (step.button case final label?) ...[
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FilledButton(
                          key: buttonKey,
                          onPressed: onButton,
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 22,
                              vertical: 14,
                            ),
                            shape: const StadiumBorder(),
                            textStyle: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          child: Text(label),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (step.effect != TutorialEffect.finish)
                TextButton(
                  onPressed: onSkip,
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF8E8E93),
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Text('Passer'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Le « coach » : un ballon de rugby dans un rond aux couleurs du club.
class _Coach extends StatelessWidget {
  const _Coach({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
      child: Transform.rotate(
        angle: -0.6,
        child: const Icon(Icons.sports_rugby, color: Colors.white, size: 28),
      ),
    );
  }
}

/// La main blanche qui montre le geste, la pointe du doigt en [tip].
class _HandIcon extends StatelessWidget {
  const _HandIcon({
    required this.tip,
    required this.scale,
    required this.opacity,
    this.flip = false,
  });

  final Offset tip;
  final double scale;
  final double opacity;

  /// Tête en bas : la main descend d'au-dessus de la cible.
  final bool flip;

  /// Où est la pointe du doigt dans l'icône `touch_app` (fraction de sa
  /// taille).
  static const _tipInIcon = Offset(0.42, 0.18);
  static const size = 68.0;
  static final _tipAlignment = Alignment(
    _tipInIcon.dx * 2 - 1,
    _tipInIcon.dy * 2 - 1,
  );

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: tip.dx - _tipInIcon.dx * size,
      top: tip.dy - _tipInIcon.dy * size,
      child: Opacity(
        opacity: opacity,
        child: Transform.rotate(
          angle: flip ? math.pi : 0,
          alignment: _tipAlignment,
          child: Transform.scale(
            scale: scale,
            alignment: _tipAlignment,
            child: const Icon(
              Icons.touch_app_rounded,
              size: size,
              color: Colors.white,
              shadows: [
                Shadow(color: Color(0xCC000000), blurRadius: 12),
                Shadow(color: Color(0x66000000), blurRadius: 2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Le voile, percé à l'endroit de la cible, et un anneau qui pulse autour.
class _SpotlightPainter extends CustomPainter {
  const _SpotlightPainter({
    required this.dim,
    required this.hole,
    required this.accent,
    required this.pulse,
  });

  /// Sans voile ([dim] faux), seulement l'anneau.
  final bool dim;
  final Rect? hole;
  final Color accent;
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final screen = Path()..addRect(Offset.zero & size);
    final veil = Paint()..color = const Color(0xC7000000);
    final hole = this.hole;
    if (hole == null) {
      if (dim) canvas.drawPath(screen, veil);
      return;
    }
    final shape = RRect.fromRectAndRadius(hole, const Radius.circular(18));
    if (dim) {
      canvas.drawPath(
        Path.combine(PathOperation.difference, screen, Path()..addRRect(shape)),
        veil,
      );
    }
    // Un halo doux, puis l'anneau net.
    canvas.drawRRect(
      shape.inflate(4 + 6 * pulse),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..color = accent.withValues(alpha: 0.25 * (1 - pulse))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawRRect(
      shape.inflate(2 + 3 * pulse),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white.withValues(alpha: 0.95 - 0.4 * pulse),
    );
  }

  @override
  bool shouldRepaint(_SpotlightPainter old) =>
      old.dim != dim ||
      old.hole != hole ||
      old.pulse != pulse ||
      old.accent != accent;
}

/// L'onde sous la pointe du doigt quand la main appuie.
class _RipplePainter extends CustomPainter {
  const _RipplePainter({required this.point, required this.t});

  final Offset point;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    canvas.drawCircle(
      point,
      10 + 30 * t,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4 * (1 - t) + 1
        ..color = Colors.white.withValues(alpha: 0.8 * (1 - t)),
    );
  }

  @override
  bool shouldRepaint(_RipplePainter old) => old.t != t || old.point != point;
}

/// La traînée derrière la main qui glisse.
class _TrailPainter extends CustomPainter {
  const _TrailPainter({
    required this.from,
    required this.to,
    required this.opacity,
  });

  final Offset from;
  final Offset to;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if ((from - to).distance < 4) return;
    canvas.drawLine(
      from,
      to,
      Paint()
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0.55 * opacity),
          ],
        ).createShader(Rect.fromPoints(from, to)),
    );
  }

  @override
  bool shouldRepaint(_TrailPainter old) =>
      old.to != to || old.opacity != opacity;
}

/// L'anneau qui se remplit sous le doigt posé (appui long).
class _HoldPainter extends CustomPainter {
  const _HoldPainter({required this.point, required this.t});

  final Offset point;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(center: point, radius: 34);
    canvas.drawCircle(
      point,
      34,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = Colors.white.withValues(alpha: 0.2),
    );
    if (t <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * t,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_HoldPainter old) => old.t != t || old.point != point;
}

/// La coche verte d'un geste réussi : elle gonfle puis s'efface.
class _BurstPainter extends CustomPainter {
  const _BurstPainter({required this.at, required this.t});

  final Offset? at;
  final double t;

  static const _green = Color(0xFF34C759);

  @override
  void paint(Canvas canvas, Size size) {
    final at = this.at;
    if (at == null || t >= 1) return;
    final grow = Curves.easeOutBack.transform((t / 0.4).clamp(0.0, 1.0));
    final fade = t < 0.6 ? 1.0 : 1 - (t - 0.6) / 0.4;
    final radius = 28 * grow;
    canvas.drawCircle(
      at,
      radius + 18 * t,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = _green.withValues(alpha: 0.6 * fade),
    );
    canvas.drawCircle(
      at,
      radius,
      Paint()..color = _green.withValues(alpha: fade),
    );
    final check = Path()
      ..moveTo(at.dx - radius * 0.42, at.dy + radius * 0.02)
      ..lineTo(at.dx - radius * 0.1, at.dy + radius * 0.34)
      ..lineTo(at.dx + radius * 0.46, at.dy - radius * 0.3);
    canvas.drawPath(
      check,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * 0.18
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white.withValues(alpha: fade),
    );
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t || old.at != at;
}
