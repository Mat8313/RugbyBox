import 'dart:async';

import 'package:flutter/material.dart';

import '../core/ui/carousel_hold.dart';

export '../core/ui/carousel_hold.dart';

/// Le carrousel de l'écran d'accueil : les pages défilent toutes seules, et
/// on peut aussi les faire glisser au doigt.
///
/// Il tourne en boucle : après la dernière page revient la première. Après
/// un glissement à la main, le compte à rebours repart de zéro, pour ne pas
/// changer de page juste sous le doigt de l'utilisateur.
///
/// Pendant un match en direct, [lockedIndex] garde une page à l'écran : le
/// carrousel y va et ne tourne plus. On peut encore glisser au doigt ; la
/// page gardée revient après [resumeLockAfter] sans toucher.
///
/// Rotation arrêtée ([interval] `null`) : la page d'accueil [homeIndex]
/// joue le rôle de la page gardée.
///
/// [frozen] (la visite guidée) : rien ne bouge tout seul, ni rotation ni
/// retour à une page gardée ; seul le doigt change de page.
class HomeCarousel extends StatefulWidget {
  const HomeCarousel({
    super.key,
    required this.pages,
    this.interval = const Duration(seconds: 12),
    this.slots,
    this.homeIndex = 0,
    this.lockedIndex,
    this.resumeLockAfter = const Duration(seconds: 30),
    this.frozen = false,
    this.onPageShown,
  }) : assert(lockedIndex == null || lockedIndex < pages.length),
       assert(homeIndex < pages.length),
       assert(slots == null || slots.length == pages.length);

  final List<Widget> pages;

  /// Temps passé sur une page avant de passer à la suivante, `null` pour
  /// ne pas tourner.
  final Duration? interval;

  /// Le nombre d'[interval] que chaque page reste à l'écran (1 par
  /// défaut) : une page qui fait tourner 4 poules en demande 4.
  final List<int>? slots;

  /// La page du démarrage.
  final int homeIndex;

  /// La page gardée à l'écran, ou `null` pour tourner.
  final int? lockedIndex;

  /// Après un glissement à la main, délai avant le retour à [lockedIndex] ;
  /// après un [CarouselHold], délai avant de reprendre la rotation.
  final Duration resumeLockAfter;

  /// Rien ne bouge tout seul.
  final bool frozen;

  /// Appelé avec l'index de chaque nouvelle page à l'écran.
  final ValueChanged<int>? onPageShown;

  @override
  State<HomeCarousel> createState() => _HomeCarouselState();
}

class _HomeCarouselState extends State<HomeCarousel> {
  // Une `PageView` sans fin, qui démarre très loin du début : on peut
  // glisser vers la gauche dès la première page. Un multiple du nombre de
  // pages, pour commencer sur la page 0.
  late final _controller = PageController(
    initialPage: widget.pages.length * 1000 + (_target ?? widget.homeIndex),
  );
  Timer? _timer;
  late int _current = _target ?? widget.homeIndex;

  /// La page où revenir sans toucher : celle du direct, sinon l'accueil
  /// quand la rotation est arrêtée, sinon aucune.
  int? get _target =>
      widget.lockedIndex ?? (widget.interval == null ? widget.homeIndex : null);

  @override
  void initState() {
    super.initState();
    _restartTimer();
  }

  @override
  void didUpdateWidget(HomeCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lockedIndex == widget.lockedIndex &&
        oldWidget.interval == widget.interval &&
        oldWidget.homeIndex == widget.homeIndex &&
        oldWidget.frozen == widget.frozen) {
      return;
    }
    _restartTimer();
    _goToLocked();
  }

  static const _slide = Duration(milliseconds: 900);
  static const _curve = Curves.easeInOutCubic;

  /// Une page gardée : un seul tic, qui y ramène. Sinon, un tic pour
  /// passer à la page suivante, rallumé à chaque changement de page.
  void _restartTimer() {
    _timer?.cancel();
    if (widget.frozen) return;
    if (_target != null) {
      _timer = Timer(widget.resumeLockAfter, _goToLocked);
      return;
    }
    final slots = widget.slots?[_current] ?? 1;
    _timer = Timer(widget.interval! * slots, () {
      if (!_controller.hasClients) return;
      _controller.nextPage(duration: _slide, curve: _curve);
    });
  }

  /// Une page a été touchée : on y reste [HomeCarousel.resumeLockAfter],
  /// puis tout reprend (page suivante, ou retour à la page gardée).
  bool _hold(CarouselHold _) {
    _timer?.cancel();
    if (widget.frozen) return true;
    _timer = Timer(
      widget.resumeLockAfter,
      _target != null
          ? _goToLocked
          : () {
              if (_controller.hasClients) {
                _controller.nextPage(duration: _slide, curve: _curve);
              }
            },
    );
    return true;
  }

  /// Va à la page gardée, dans le même tour de la boucle que la page
  /// affichée (au plus quelques pages à traverser).
  void _goToLocked() {
    if (widget.frozen) return;
    final locked = _target;
    if (locked == null || !_controller.hasClients) return;
    final page = _controller.page!.round();
    final target = page - page % widget.pages.length + locked;
    if (target == page) return;
    _controller.animateToPage(target, duration: _slide, curve: _curve);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.pages.length;

    return Stack(
      children: [
        NotificationListener<CarouselHold>(
          onNotification: _hold,
          child: PageView.builder(
            controller: _controller,
            onPageChanged: (index) {
              setState(() => _current = index % count);
              _restartTimer();
              widget.onPageShown?.call(index % count);
            },
            itemBuilder: (_, index) => widget.pages[index % count],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 10,
          child: _Dots(count: count, current: _current),
        ),
      ],
    );
  }
}

/// Les petits points du bas : la page affichée est un trait plus long.
///
/// Gris moyen : lisible sur fond clair, noir, ou embrasé.
class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == current ? 18 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: i == current
                  ? const Color(0xB38E8E93)
                  : const Color(0x558E8E93),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
      ],
    );
  }
}
