import 'package:flutter/widgets.dart';

/// Marque une cible de la visite guidée : la surcouche l'éclaire quand
/// l'étape en cours la vise (`TutorialStep.target == id`).
///
/// Sans effet hors visite : un simple enregistrement de sa position.
class TutorialAnchor extends StatefulWidget {
  const TutorialAnchor({super.key, required this.id, required this.child});

  final String id;
  final Widget child;

  @override
  State<TutorialAnchor> createState() => _TutorialAnchorState();

  /// Toutes les ancres en vie, par id. Plusieurs peuvent porter le même
  /// id (la flèche de retour de chaque page, les pages voisines du
  /// carrousel) : [find] choisit celle qu'on voit.
  static final _anchors = <String, Set<_TutorialAnchorState>>{};

  /// L'ancre [id] de la page du dessus du `Navigator` la plus à l'écran
  /// (les pages voisines du carrousel sont construites hors champ). Rend
  /// son rectangle dans le repère de [overlay] et son contexte : une ancre
  /// encore hors de l'écran (bas d'une liste) est rendue aussi, pour que la
  /// surcouche la fasse défiler jusqu'à l'écran.
  static ({Rect rect, BuildContext context})? find(
    String id,
    RenderBox overlay,
  ) {
    final bounds = Offset.zero & overlay.size;
    ({Rect rect, BuildContext context})? best;
    var bestArea = -1.0;
    for (final anchor in _anchors[id] ?? const <_TutorialAnchorState>{}) {
      if (!anchor.mounted) continue;
      final route = ModalRoute.of(anchor.context);
      if (route != null && !route.isCurrent) continue;
      final box = anchor.context.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final rect = Rect.fromPoints(
        overlay.globalToLocal(box.localToGlobal(Offset.zero)),
        overlay.globalToLocal(
          box.localToGlobal(box.size.bottomRight(Offset.zero)),
        ),
      );
      final visible = rect.intersect(bounds);
      final area = visible.width <= 0 || visible.height <= 0
          ? 0.0
          : visible.width * visible.height;
      if (area > bestArea) {
        bestArea = area;
        best = (rect: rect, context: anchor.context);
      }
    }
    return best;
  }
}

class _TutorialAnchorState extends State<TutorialAnchor> {
  @override
  void initState() {
    super.initState();
    TutorialAnchor._anchors.putIfAbsent(widget.id, () => {}).add(this);
  }

  @override
  void didUpdateWidget(TutorialAnchor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id == widget.id) return;
    TutorialAnchor._anchors[oldWidget.id]?.remove(this);
    TutorialAnchor._anchors.putIfAbsent(widget.id, () => {}).add(this);
  }

  @override
  void dispose() {
    TutorialAnchor._anchors[widget.id]?.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
