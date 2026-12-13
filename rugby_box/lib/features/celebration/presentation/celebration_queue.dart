import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../favorite/presentation/favorite_providers.dart';
import '../domain/score_event.dart';

/// Une animation en attente. [serial] la distingue d'une autre identique
/// (deux pénalités de suite à 3-0 puis 6-0 ne le sont pas, mais deux
/// injectées à la main par le simulateur peuvent l'être).
typedef QueuedScore = ({int serial, ScoreEvent event});

/// Les animations à jouer, dans l'ordre : la première est à l'écran.
///
/// Alimentée par le match du favori : à chaque nouveau relevé, l'écart
/// avec le précédent donne zéro, une ou deux animations ([scoreEvents]).
/// Rien au démarrage de l'app (pas de relevé d'avant), ni quand le favori
/// change de match.
final celebrationQueueProvider =
    NotifierProvider<CelebrationQueue, List<QueuedScore>>(CelebrationQueue.new);

class CelebrationQueue extends Notifier<List<QueuedScore>> {
  int _serial = 0;

  @override
  List<QueuedScore> build() {
    ref.listen(favoriteMatchProvider, (previous, next) {
      // `value` reste là pendant un rafraîchissement : seul un vrai relevé
      // de chaque côté compte.
      final before = previous?.value;
      final after = next.value;
      if (before == null || after == null || before.id != after.id) return;
      scoreEvents(before, after).forEach(add);
    });
    return const [];
  }

  /// Met [event] au bout de la file (le simulateur s'en sert aussi).
  void add(ScoreEvent event) {
    state = [...state, (serial: _serial++, event: event)];
  }

  /// L'animation à l'écran est finie : place à la suivante.
  void done() {
    if (state.isNotEmpty) state = state.sublist(1);
  }
}
