import 'dart:async';

import 'package:flutter/material.dart';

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
class HomeCarousel extends StatefulWidget {
  const HomeCarousel({
    super.key,
    required this.pages,
    this.interval = const Duration(seconds: 12),
    this.lockedIndex,
    this.resumeLockAfter = const Duration(seconds: 30),
  }) : assert(lockedIndex == null || lockedIndex < pages.length);

  final List<Widget> pages;

  /// Temps passé sur chaque page avant de passer à la suivante.
  final Duration interval;

  /// La page gardée à l'écran, ou `null` pour tourner.
  final int? lockedIndex;

  /// Après un glissement à la main, délai avant le retour à [lockedIndex].
  final Duration resumeLockAfter;

  @override
  State<HomeCarousel> createState() => _HomeCarouselState();
}

class _HomeCarouselState extends State<HomeCarousel> {
  // Une `PageView` sans fin, qui démarre très loin du début : on peut
  // glisser vers la gauche dès la première page. Un multiple du nombre de
  // pages, pour commencer sur la page 0.
  late final _controller = PageController(
    initialPage: widget.pages.length * 1000 + (widget.lockedIndex ?? 0),
  );
  Timer? _timer;
  late int _current = widget.lockedIndex ?? 0;

  @override
  void initState() {
    super.initState();
    _restartTimer();
  }

  @override
  void didUpdateWidget(HomeCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lockedIndex == widget.lockedIndex) return;
    _restartTimer();
    _goToLocked();
  }

  static const _slide = Duration(milliseconds: 900);
  static const _curve = Curves.easeInOutCubic;

  /// Verrouillé : un seul tic, qui ramène à la page gardée. Sinon, un tic
  /// par page.
  void _restartTimer() {
    _timer?.cancel();
    if (widget.lockedIndex != null) {
      _timer = Timer(widget.resumeLockAfter, _goToLocked);
      return;
    }
    _timer = Timer.periodic(widget.interval, (_) {
      if (!_controller.hasClients) return;
      _controller.nextPage(duration: _slide, curve: _curve);
    });
  }

  /// Va à la page gardée, dans le même tour de la boucle que la page
  /// affichée (au plus quelques pages à traverser).
  void _goToLocked() {
    final locked = widget.lockedIndex;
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
        PageView.builder(
          controller: _controller,
          onPageChanged: (index) {
            setState(() => _current = index % count);
            _restartTimer();
          },
          itemBuilder: (_, index) => widget.pages[index % count],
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
