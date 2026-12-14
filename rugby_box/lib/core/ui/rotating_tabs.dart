import 'dart:async';

import 'package:flutter/material.dart';

import 'box_palette.dart';
import 'carousel_hold.dart';

/// Des groupes (poules, compétitions) montrés l'un après l'autre, un toutes
/// les [interval], avec des onglets au-dessus pour aller droit à l'un
/// d'eux.
///
/// Un appui sur un onglet le montre tout de suite, arrête la rotation
/// pendant [pauseAfterTap] et prévient le carrousel de l'accueil
/// ([CarouselHold]) : la page ne part pas sous le doigt. Un seul groupe :
/// ni onglet ni rotation.
class RotatingTabs extends StatefulWidget {
  const RotatingTabs({
    super.key,
    required this.labels,
    required this.builder,
    this.start = 0,
    this.interval = const Duration(seconds: 12),
    this.pauseAfterTap = const Duration(seconds: 30),
  });

  /// Le nom de chaque groupe, dans l'ordre des onglets.
  final List<String> labels;

  /// Le contenu du groupe à l'index donné.
  final Widget Function(int index) builder;

  /// Le groupe montré d'abord (celui du favori).
  final int start;

  final Duration interval;
  final Duration pauseAfterTap;

  @override
  State<RotatingTabs> createState() => _RotatingTabsState();
}

class _RotatingTabsState extends State<RotatingTabs> {
  late int _index = widget.start;
  Timer? _timer;

  int get _count => widget.labels.length;

  @override
  void initState() {
    super.initState();
    _schedule(widget.interval);
  }

  /// Un seul minuteur à la fois : le prochain changement de groupe.
  void _schedule(Duration delay) {
    _timer?.cancel();
    _timer = Timer(delay, () {
      if (_count > 1) setState(() => _index = (_index + 1) % _count);
      _schedule(widget.interval);
    });
  }

  void _select(int index) {
    setState(() => _index = index);
    _schedule(widget.pauseAfterTap);
    const CarouselHold().dispatch(context);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Moins de groupes qu'avant (données rechargées) : on reste dedans.
    final index = _index % _count;
    final content = AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: KeyedSubtree(key: ValueKey(index), child: widget.builder(index)),
    );
    if (_count == 1) return content;

    return Column(
      children: [
        // Une seule ligne : des noms longs rapetissent au lieu de déborder.
        FittedBox(
          key: const ValueKey('rotating-tabs'),
          fit: BoxFit.scaleDown,
          child: Row(
            children: [
              for (var i = 0; i < _count; i++)
                _Tab(
                  widget.labels[i],
                  selected: i == index,
                  onTap: () => _select(i),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(child: content),
      ],
    );
  }
}

/// Un onglet : une pastille pleine pour le groupe affiché.
class _Tab extends StatelessWidget {
  const _Tab(this.label, {required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // Une cible de doigt plus haute que la pastille visible.
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: selected
                  ? palette.foreground.withValues(alpha: 0.12)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected ? Colors.transparent : palette.line,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? palette.foreground : palette.muted,
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
