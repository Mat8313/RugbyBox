import 'dart:async';

import 'package:flutter/material.dart';

/// Le carrousel de l'écran d'accueil : les pages défilent toutes seules, et
/// on peut aussi les faire glisser au doigt.
///
/// Il tourne en boucle : après la dernière page revient la première. Après
/// un glissement à la main, le compte à rebours repart de zéro, pour ne pas
/// changer de page juste sous le doigt de l'utilisateur.
class HomeCarousel extends StatefulWidget {
  const HomeCarousel({
    super.key,
    required this.pages,
    this.interval = const Duration(seconds: 12),
  });

  final List<Widget> pages;

  /// Temps passé sur chaque page avant de passer à la suivante.
  final Duration interval;

  @override
  State<HomeCarousel> createState() => _HomeCarouselState();
}

class _HomeCarouselState extends State<HomeCarousel> {
  // Une `PageView` sans fin, qui démarre très loin du début : on peut
  // glisser vers la gauche dès la première page. Un multiple du nombre de
  // pages, pour commencer sur la page 0.
  late final _controller = PageController(
    initialPage: widget.pages.length * 1000,
  );
  Timer? _timer;
  int _current = 0;

  @override
  void initState() {
    super.initState();
    _restartTimer();
  }

  void _restartTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(widget.interval, (_) {
      if (!_controller.hasClients) return;
      _controller.nextPage(
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeInOutCubic,
      );
    });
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
