import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/domain/match.dart';
import '../../../core/domain/team.dart';

part 'score_event.freezed.dart';

/// Ce qu'un écart de score entre deux relevés d'ESPN veut dire. ESPN ne
/// dit pas quoi (on le saurait par le `summary`, un appel de plus) : on le
/// devine aux points, 30 s après.
enum ScoreKind {
  /// +5.
  tryScored,

  /// +7 : l'essai et sa transformation tombés entre deux relevés.
  convertedTry,

  /// +2.
  conversion,

  /// +3 : une pénalité, plus rarement un drop.
  penalty,

  /// Tout autre écart (deux essais d'un coup…) : on montre les points.
  points,
}

/// Le genre de points d'après l'écart [points] (positif).
ScoreKind scoreKindOf(int points) => switch (points) {
  5 => ScoreKind.tryScored,
  7 => ScoreKind.convertedTry,
  2 => ScoreKind.conversion,
  3 => ScoreKind.penalty,
  _ => ScoreKind.points,
};

/// Une équipe qui marque : de quoi jouer une animation, score qui défile
/// compris.
@freezed
class const ScoreEvent({
  /// L'équipe qui marque.
  required final Team team,

  /// Vrai pour l'équipe qui reçoit.
  required final bool home,

  required final ScoreKind kind,

  /// Les points marqués (positif).
  required final int points,

  /// Le score affiché avant l'animation…
  required final int homeBefore,
  required final int awayBefore,

  /// … et après.
  required final int homeAfter,
  required final int awayAfter,
}) with _$ScoreEvent;

/// Les animations à jouer entre deux relevés [before] et [after] du même
/// match, dans l'ordre : l'équipe qui reçoit d'abord, puis l'autre.
///
/// Chaque animation part du score où la précédente s'est arrêtée. Un score
/// qui ne bouge pas ou qui recule (correction d'ESPN) ne donne rien. Un
/// score absent (match pas commencé) compte pour 0.
List<ScoreEvent> scoreEvents(Match before, Match after) {
  final homeBefore = before.homeScore ?? 0;
  final awayBefore = before.awayScore ?? 0;
  final homeAfter = after.homeScore ?? 0;
  final awayAfter = after.awayScore ?? 0;

  return [
    if (homeAfter > homeBefore)
      ScoreEvent(
        team: after.homeTeam,
        home: true,
        kind: scoreKindOf(homeAfter - homeBefore),
        points: homeAfter - homeBefore,
        homeBefore: homeBefore,
        awayBefore: awayBefore,
        homeAfter: homeAfter,
        // L'autre camp n'a pas encore bougé.
        awayAfter: awayBefore,
      ),
    if (awayAfter > awayBefore)
      ScoreEvent(
        team: after.awayTeam,
        home: false,
        kind: scoreKindOf(awayAfter - awayBefore),
        points: awayAfter - awayBefore,
        // Le score de l'équipe qui reçoit est déjà le nouveau : celui que
        // la première animation a laissé, ou celui d'après une correction
        // d'ESPN (un recul ne s'anime pas, mais il s'affiche).
        homeBefore: homeAfter,
        awayBefore: awayBefore,
        homeAfter: homeAfter,
        awayAfter: awayAfter,
      ),
  ];
}
