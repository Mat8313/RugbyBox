import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/club_colors.dart';
import '../../tutorial/domain/tutorial_script.dart';
import '../../tutorial/presentation/tutorial_notifier.dart';
import '../domain/score_event.dart';
import 'celebration_queue.dart';

/// Au-dessus du carrousel : joue la première animation de la file, puis
/// la suivante. Rien à l'écran quand la file est vide. Un appui passe
/// l'animation.
class CelebrationLayer extends ConsumerWidget {
  const CelebrationLayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue = ref.watch(celebrationQueueProvider);
    if (queue.isEmpty) return const SizedBox.shrink();
    final current = queue.first;
    void done() {
      ref.read(celebrationQueueProvider.notifier).done();
      reportTutorial(context, TutorialAction.celebrationDone);
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: done,
      // Une clé par animation : la suivante repart de zéro, même si elle
      // ressemble à la précédente.
      child: TryCelebration(
        key: ValueKey(current.serial),
        event: current.event,
        onDone: done,
      ),
    );
  }
}

/// Le libellé de l'animation.
String scoreKindLabel(ScoreEvent event) => switch (event.kind) {
  ScoreKind.tryScored => 'Essai',
  ScoreKind.convertedTry => 'Essai transformé',
  ScoreKind.conversion => 'Transformation',
  ScoreKind.penalty => 'Pénalité',
  ScoreKind.points => '+${event.points} points',
};

/// Durée totale d'une animation.
const celebrationDuration = Duration(milliseconds: 4700);

// La partition, en millisecondes depuis le début.
const _fadeIn = 300.0; // le voile apparaît
const _flight = 1350.0; // le ballon vole
const _hit = _fadeIn + _flight; // il passe entre les poteaux
const _fadeOutStart = 4150.0; // le voile s'efface

/// Un ballon tiré du coin du terrain passe entre les poteaux, l'écran
/// tremble, des confettis aux couleurs du club partent, le libellé tombe
/// lettre par lettre et le score défile jusqu'au nouveau.
///
/// Les poteaux sont à droite quand l'équipe qui reçoit marque, à gauche
/// sinon ; en portrait, en haut, le texte dessous. Dessinée dans un repère
/// fixe (640×360, ou 360×640 en portrait), mis à l'échelle de l'écran.
class TryCelebration extends StatefulWidget {
  const TryCelebration({super.key, required this.event, required this.onDone});

  final ScoreEvent event;
  final VoidCallback onDone;

  @override
  State<TryCelebration> createState() => _TryCelebrationState();
}

class _TryCelebrationState extends State<TryCelebration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: celebrationDuration,
  );

  /// Les confettis, tirés une fois pour toutes (même seed : même gerbe).
  late final List<_Confetto> _confetti = _Confetto.burst(widget.event);

  @override
  void initState() {
    super.initState();
    _controller.forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final portrait = constraints.maxHeight > constraints.maxWidth;
        final geometry = _Geometry(portrait: portrait, home: widget.event.home);
        return AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final ms = _controller.value * celebrationDuration.inMilliseconds;
            final opacity =
                _segment(ms, 0, _fadeIn) *
                (1 - _segment(ms, _fadeOutStart, 550));
            return Opacity(
              opacity: opacity,
              child: CustomPaint(
                painter: _BackdropPainter(geometry, _teamColor(widget.event)),
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: geometry.width,
                    height: geometry.height,
                    child: _Scene(
                      event: widget.event,
                      geometry: geometry,
                      confetti: _confetti,
                      ms: ms,
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// La scène à l'instant [ms] : terrain, poteaux, ballon, confettis, texte.
class _Scene extends StatelessWidget {
  const _Scene({
    required this.event,
    required this.geometry,
    required this.confetti,
    required this.ms,
  });

  final ScoreEvent event;
  final _Geometry geometry;
  final List<_Confetto> confetti;
  final double ms;

  @override
  Widget build(BuildContext context) {
    final g = geometry;
    final label = scoreKindLabel(event);
    final long = label.length > 10;
    final labelSize = g.portrait ? (long ? 34.0 : 48.0) : (long ? 40.0 : 60.0);

    // Après le but : tremblement, éclair blanc, nom, score.
    final sinceHit = ms - _hit;
    final shake = sinceHit >= 0 && sinceHit < 450
        ? _shakeOffset(sinceHit / 450)
        : Offset.zero;
    final flash = sinceHit >= 0 ? 0.55 * (1 - _segment(sinceHit, 0, 550)) : 0.0;
    final who = _ease(_segment(ms, _hit + 100, 400));
    final scoreIn = _segment(ms, _hit + 350, 400);
    final count = Curves.easeOutCubic.transform(_segment(ms, _hit + 350, 700));

    final text = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Opacity(
          opacity: 0.85 * who,
          child: Transform.translate(
            offset: Offset(0, 8 * (1 - who)),
            child: Text(
              event.team.name.toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 3.6,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, char) in label.characters.indexed)
                _Letter(
                  char: char,
                  progress: _segment(ms, _hit + i * 32, 550),
                  size: labelSize,
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Opacity(
          opacity: scoreIn,
          child: _ScoreLine(event: event, progress: count),
        ),
      ],
    );

    return Stack(
      children: [
        Transform.translate(
          offset: shake,
          child: CustomPaint(
            size: Size(g.width, g.height),
            painter: _FieldPainter(
              geometry: g,
              shortName: event.team.shortName,
              confetti: confetti,
              ms: ms,
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: ColoredBox(color: Colors.white.withValues(alpha: flash)),
          ),
        ),
        if (g.portrait)
          Positioned(
            left: 12,
            right: 12,
            top: g.height * 0.58,
            bottom: 0,
            child: Center(child: text),
          )
        else
          Positioned(
            top: 0,
            bottom: 0,
            width: g.width * 0.52,
            left: event.home ? 0 : null,
            right: event.home ? null : 0,
            child: Center(child: text),
          ),
      ],
    );
  }
}

/// Une lettre du libellé, qui tombe en rebondissant.
class _Letter extends StatelessWidget {
  const _Letter({
    required this.char,
    required this.progress,
    required this.size,
  });

  final String char;
  final double progress;
  final double size;

  /// cubic-bezier(.2, 1.6, .4, 1) de la maquette : dépasse, puis revient.
  static const _bounce = Cubic(0.2, 1.6, 0.4, 1);

  @override
  Widget build(BuildContext context) {
    final p = _bounce.transform(progress);
    return Opacity(
      opacity: progress.clamp(0.0, 1.0),
      child: Transform(
        alignment: Alignment.bottomCenter,
        transform: Matrix4.identity()
          ..translateByDouble(0, 34 * (1 - p), 0, 1)
          ..rotateZ(-8 * math.pi / 180 * (1 - p))
          ..scaleByDouble(0.5 + 0.5 * p, 0.5 + 0.5 * p, 1, 1),
        child: Text(
          char,
          style: TextStyle(
            color: Colors.white,
            fontSize: size,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.04 * size,
            height: 1,
          ),
        ),
      ),
    );
  }
}

/// « 12 – 10 » qui défile de l'ancien score au nouveau, le camp qui marque
/// en gras.
class _ScoreLine extends StatelessWidget {
  const _ScoreLine({required this.event, required this.progress});

  final ScoreEvent event;
  final double progress;

  @override
  Widget build(BuildContext context) {
    int roll(int from, int to) => (from + (to - from) * progress).round();
    const light = TextStyle(fontWeight: FontWeight.w200);
    const bold = TextStyle(fontWeight: FontWeight.w600);
    return Text.rich(
      TextSpan(
        style: const TextStyle(
          color: Colors.white,
          fontSize: 38,
          letterSpacing: -1.1,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
        children: [
          TextSpan(
            text: '${roll(event.homeBefore, event.homeAfter)}',
            style: event.home ? bold : light,
          ),
          const TextSpan(text: ' – ', style: light),
          TextSpan(
            text: '${roll(event.awayBefore, event.awayAfter)}',
            style: event.home ? light : bold,
          ),
        ],
      ),
    );
  }
}

/// Les cotes de la maquette, en paysage (640×360) ou en portrait
/// (360×640). Les poteaux sont du côté opposé au texte.
class _Geometry {
  _Geometry({required this.portrait, required this.home})
    : width = portrait ? 360 : 640,
      height = portrait ? 640 : 360,
      postsX = portrait
          ? (home ? 0.64 : 0.36) * 360
          : (home ? 0.72 : 0.28) * 640,
      halfGap = portrait ? 42 : 46,
      top = portrait ? 70 : 36,
      bottom = portrait ? 330 : 285,
      bar = portrait ? 228 : 182,
      arc = portrait ? 240 : 140,
      endY = portrait ? 150 : 104;

  final bool portrait;
  final bool home;
  final double width;
  final double height;

  /// Milieu des poteaux, demi-écart, haut, pied (la ligne d'essai), barre.
  final double postsX;
  final double halfGap;
  final double top;
  final double bottom;
  final double bar;

  /// Hauteur de la cloche du tir, et hauteur où le ballon finit.
  final double arc;
  final double endY;

  /// Le ballon part du coin du terrain, du côté du texte.
  Offset get start => Offset(
    home ? (portrait ? 30 : 40) : width - (portrait ? 30 : 40),
    height - 14,
  );

  /// Distance du tir sous laquelle l'ombre du ballon disparaît.
  double get shadowFade => portrait ? 420 : 260;
}

/// Position du ballon à l'instant [t] du vol (0 → 1).
({Offset ball, double scale, Offset shadow}) _ballAt(_Geometry g, double t) {
  final e = 1 - math.pow(1 - t, 2.2).toDouble();
  final start = g.start;
  final x = start.dx + (g.postsX - start.dx) * e;
  final base = start.dy + (g.endY - start.dy) * e;
  final y = base - g.arc * 4 * e * (1 - e);
  final ground = start.dy + (g.bottom - start.dy) * e;
  return (
    ball: Offset(x, y),
    scale: 1.75 / (1 + 2.5 * e),
    shadow: Offset(x, ground),
  );
}

/// Le voile derrière la scène : la couleur du club autour des poteaux, du
/// noir ailleurs. Hors du repère mis à l'échelle, il couvre tout l'écran.
class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.geometry, this.color);

  final _Geometry geometry;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(
      geometry.postsX / geometry.width * size.width,
      0.38 * size.height,
    );
    final radius = [
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ].map((corner) => (corner - center).distance).reduce(math.max);
    // Noir opaque dessous : la maquette floutait la page derrière, trop
    // cher pour le Pi (`BackdropFilter`) ; ici, elle disparaît.
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = Colors.black)
      ..drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ui.Gradient.radial(
            center,
            radius,
            [
              color.withValues(alpha: 0.7),
              Colors.black.withValues(alpha: 0.92),
            ],
            [0, 0.62],
          ),
      );
  }

  @override
  bool shouldRepaint(_BackdropPainter old) =>
      old.color != color || old.geometry.postsX != geometry.postsX;
}

/// Terrain, poteaux, ballon et sa traînée, confettis.
class _FieldPainter extends CustomPainter {
  _FieldPainter({
    required this.geometry,
    required this.shortName,
    required this.confetti,
    required this.ms,
  });

  final _Geometry geometry;

  /// Sigle du club qui marque (ses couleurs).
  final String shortName;
  final List<_Confetto> confetti;
  final double ms;

  @override
  void paint(Canvas canvas, Size size) {
    final g = geometry;
    final t = _segment(ms, _fadeIn, _flight);
    final e = 1 - math.pow(1 - t, 2.2).toDouble();
    final hit = ms >= _hit;

    // Le terrain s'approche pendant le tir (zoom de 9 % vers la barre).
    canvas.save();
    final zoom = 1 + 0.09 * e;
    canvas
      ..translate(g.postsX, g.bar)
      ..scale(zoom)
      ..translate(-g.postsX, -g.bar);

    _paintGround(canvas);
    _paintPosts(canvas, glow: hit ? _glow(ms - _hit) : 0);
    if (!hit) _paintTrail(canvas, t);
    _paintBall(canvas, t);
    if (hit) _paintConfetti(canvas, ms - _hit);
    canvas.restore();
  }

  void _paintGround(Canvas canvas) {
    final g = geometry;
    final grass = Rect.fromLTRB(0, g.bottom, g.width, g.height);
    canvas.drawRect(
      grass,
      Paint()
        ..shader = ui.Gradient.linear(grass.topCenter, grass.bottomCenter, [
          const Color(0x801F6B3A),
          const Color(0xF206210F),
        ]),
    );
    final lines = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..strokeWidth = 1;
    for (var k = -6; k <= 6; k++) {
      canvas.drawLine(
        Offset(g.postsX + k * 12, g.bottom),
        Offset(g.postsX + k * g.width * 0.2, g.height),
        lines,
      );
    }
    canvas
      ..drawLine(
        Offset(0, g.bottom),
        Offset(g.width, g.bottom),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.6)
          ..strokeWidth = 2,
      )
      ..drawOval(
        Rect.fromCenter(
          center: Offset(g.postsX, g.bottom + 3),
          width: 2 * (g.halfGap + 34),
          height: 12,
        ),
        Paint()..color = Colors.black.withValues(alpha: 0.4),
      );
  }

  void _paintPosts(Canvas canvas, {required double glow}) {
    final g = geometry;
    final left = g.postsX - g.halfGap;
    final right = g.postsX + g.halfGap;
    final metal = Paint()
      ..shader = ui.Gradient.linear(Offset(left, 0), Offset(right, 0), [
        Colors.white,
        const Color(0xFFAEB4BF),
      ]);
    final uprights = [
      RRect.fromLTRBR(
        left - 3.5,
        g.top,
        left + 3.5,
        g.bottom,
        const Radius.circular(3),
      ),
      RRect.fromLTRBR(
        right - 3.5,
        g.top,
        right + 3.5,
        g.bottom,
        const Radius.circular(3),
      ),
      RRect.fromLTRBR(
        left,
        g.bar - 3,
        right,
        g.bar + 3,
        const Radius.circular(2),
      ),
    ];
    // Au but, les poteaux s'illuminent : halo blanc, puis à la couleur du
    // club.
    if (glow > 0) {
      for (final (color, blur) in [
        (Colors.white, 10.0),
        (clubGlow(shortName), 22.0),
      ]) {
        final halo = Paint()
          ..color = color.withValues(alpha: glow)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur / 2);
        for (final r in uprights) {
          canvas.drawRRect(r, halo);
        }
      }
    }
    for (final r in uprights) {
      canvas.drawRRect(r, metal);
    }
    // Les protections au pied des poteaux, aux couleurs du club.
    final pad = Paint()..color = clubColorsOf(shortName).primary;
    final padEdge = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final x in [left, right]) {
      final r = RRect.fromLTRBR(
        x - 9,
        g.bottom - 46,
        x + 9,
        g.bottom,
        const Radius.circular(4),
      );
      canvas
        ..drawRRect(r, pad)
        ..drawRRect(r, padEdge);
    }
  }

  void _paintTrail(Canvas canvas, double t) {
    // Dix ronds de plus en plus petits sur les positions passées
    // (une image sur deux, à 60 images par seconde).
    const step = 2 * 1000 / 60 / _flight;
    for (var k = 0; k < 10; k++) {
      final past = t - (k * 2 + 1) * step / 2;
      if (past <= 0) break;
      final at = _ballAt(geometry, past);
      canvas.drawCircle(
        at.ball,
        7 * at.scale * (1 - k / 10),
        Paint()..color = Colors.white.withValues(alpha: 0.28 * (1 - k / 10)),
      );
    }
  }

  void _paintBall(Canvas canvas, double t) {
    final at = _ballAt(geometry, t);
    final g = geometry;

    // L'ombre, qui pâlit quand le ballon monte.
    final shadowOpacity = math.max(
      0.0,
      1 - (at.shadow.dy - at.ball.dy) / g.shadowFade,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: at.shadow,
        width: 32 * at.scale,
        height: 8 * at.scale,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.5 * shadowOpacity),
    );

    canvas
      ..save()
      ..translate(at.ball.dx, at.ball.dy)
      ..rotate(t * 840 * math.pi / 180 * (g.home ? 1 : -1))
      ..scale(at.scale);
    const ball = Rect.fromLTRB(-17, -10.5, 17, 10.5);
    canvas
      ..drawOval(
        ball,
        Paint()
          ..shader = ui.Gradient.radial(const Offset(-5.1, -4.2), 21, [
            Colors.white,
            const Color(0xFFCDBFA6),
          ]),
      )
      ..drawOval(
        ball,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.25)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8,
      );
    // La couture, en pointillé rouge, et un reflet.
    final seam = Paint()
      ..color = const Color(0xFFC0392B)
      ..strokeWidth = 1.6;
    for (var x = -9.0; x < 9; x += 4.2) {
      canvas.drawLine(Offset(x, 0), Offset(math.min(x + 2.2, 9), 0), seam);
    }
    canvas
      ..drawPath(
        Path()
          ..moveTo(-16, -2)
          ..quadraticBezierTo(0, -9, 16, -2),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.15)
          ..style = PaintingStyle.stroke,
      )
      ..restore();
  }

  void _paintConfetti(Canvas canvas, double sinceHit) {
    final age = sinceHit / 1600;
    if (age >= 1) return;
    // La maquette avance chaque confetti image par image (60 par seconde) :
    // même trajectoire, calculée d'un coup pour l'image n.
    final n = sinceHit / (1000 / 60);
    final drag = (1 - math.pow(0.985, n)) / (1 - 0.985);
    final origin = Offset(geometry.postsX, geometry.endY);
    for (final c in confetti) {
      final x = origin.dx + c.vx * drag;
      final y = origin.dy + c.vy * n + 0.2 * n * (n - 1) / 2;
      canvas
        ..save()
        ..translate(x, y)
        ..rotate((c.rotation + c.spin * n) * math.pi / 180);
      canvas
        ..drawRect(
          const Rect.fromLTWH(0, 0, 6, 3),
          Paint()..color = c.color.withValues(alpha: 1 - age),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_FieldPainter old) => old.ms != ms;
}

/// Un confetti : vitesse de départ, angle, rotation par image, couleur.
class _Confetto {
  const _Confetto(this.vx, this.vy, this.rotation, this.spin, this.color);

  final double vx;
  final double vy;
  final double rotation;
  final double spin;
  final Color color;

  /// 44 confettis dans toutes les directions, un peu vers le haut, aux
  /// couleurs du club, blancs et jaunes.
  static List<_Confetto> burst(ScoreEvent event) {
    final colors = clubColorsOf(event.team.shortName);
    final palette = [
      colors.primary,
      colors.onPrimary,
      Colors.white,
      const Color(0xFFFFD60A),
    ];
    final random = math.Random(event.homeAfter * 100 + event.awayAfter);
    return [
      for (var k = 0; k < 44; k++)
        () {
          final angle = random.nextDouble() * math.pi * 2;
          final speed = 2 + random.nextDouble() * 4.5;
          return _Confetto(
            math.cos(angle) * speed,
            math.sin(angle) * speed - 2.5,
            random.nextDouble() * 360,
            (random.nextDouble() - 0.5) * 24,
            palette[k % palette.length],
          );
        }(),
    ];
  }
}

/// La couleur du voile : l'accent du club (sa seconde couleur s'il est
/// blanc ou noir).
Color _teamColor(ScoreEvent event) => clubAccent(event.team.shortName);

/// Avancement de 0 à 1 d'un segment qui commence à [start] et dure
/// [length] millisecondes.
double _segment(double ms, double start, double length) =>
    ((ms - start) / length).clamp(0.0, 1.0);

double _ease(double t) => Curves.ease.transform(t);

/// Intensité du halo des poteaux : monte, tient, retombe en 900 ms.
double _glow(double sinceHit) {
  final k = sinceHit / 900;
  if (k >= 1) return 0;
  if (k < 0.25) return k / 0.25;
  if (k < 0.6) return 1;
  return 1 - (k - 0.6) / 0.4;
}

/// Le tremblement de la maquette (`shake`), à l'instant [k] (0 → 1).
Offset _shakeOffset(double k) {
  const keys = [
    (0.0, Offset.zero),
    (0.15, Offset(-5, 3)),
    (0.35, Offset(5, -3)),
    (0.55, Offset(-3, 2)),
    (0.75, Offset(2, -1)),
    (1.0, Offset.zero),
  ];
  for (var i = 1; i < keys.length; i++) {
    final (k1, o1) = keys[i];
    if (k <= k1) {
      final (k0, o0) = keys[i - 1];
      return Offset.lerp(o0, o1, (k - k0) / (k1 - k0))!;
    }
  }
  return Offset.zero;
}
