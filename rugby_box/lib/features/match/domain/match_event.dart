import 'package:freezed_annotation/freezed_annotation.dart';

part 'match_event.freezed.dart';

/// Ce qui arrive pendant un match et qu'on montre dans le fil : les points
/// et les cartons (pas les remplacements, trop nombreux).
enum MatchEventKind {
  tryScored(5),
  conversion(2),
  penaltyGoal(3),
  dropGoal(3),
  penaltyTry(7),
  yellowCard(0),
  redCard(0);

  const MatchEventKind(this.points);

  /// Les points marqués (0 pour un carton).
  final int points;
}

/// Un événement du fil du match.
@freezed
class const MatchEvent({
  required final MatchEventKind kind,

  /// La minute telle qu'ESPN l'affiche : `22'`, `40+2'`.
  required final String clock,

  /// Vrai pour l'équipe qui reçoit.
  required final bool home,

  /// Le joueur, `null` quand il n'y en a pas (essai de pénalité).
  required final String? player,

  /// Le score juste après l'événement.
  required final int homeScore,
  required final int awayScore,
}) with _$MatchEvent;

extension MatchEventTries on List<MatchEvent> {
  /// Les essais de chaque équipe (un essai de pénalité compte).
  ({int home, int away}) get tries {
    final all = where(
      (e) =>
          e.kind == MatchEventKind.tryScored ||
          e.kind == MatchEventKind.penaltyTry,
    );
    return (
      home: all.where((e) => e.home).length,
      away: all.where((e) => !e.home).length,
    );
  }
}
