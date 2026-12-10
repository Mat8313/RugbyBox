import '../../../core/domain/match.dart';
import '../../../core/time/paris_time.dart';

/// Une journée de Top 14 s'étale au plus du vendredi au dimanche : deux
/// jours après le premier match.
const roundSpanDays = 2;

/// Les matchs de la prochaine journée parmi [upcoming], triés par coup
/// d'envoi : le premier match prévu, et ceux qui tombent dans les
/// [roundSpanDays] jours (de Paris) qui suivent.
///
/// Un match reporté ou annulé ne peut pas ouvrir la journée (il n'a plus
/// de vraie date), mais reste affiché s'il tombe dedans.
List<Match> nextRound(List<Match> upcoming) {
  final sorted = [...upcoming]
    ..sort((a, b) => a.kickoffUtc.compareTo(b.kickoffUtc));
  final first = sorted
      .where((match) => match.status == MatchStatus.planned)
      .firstOrNull;
  if (first == null) return [];

  final firstDay = parisDay(first.kickoffUtc);
  return [
    for (final match in sorted)
      if (!match.kickoffUtc.isBefore(first.kickoffUtc) &&
          parisDay(match.kickoffUtc).difference(firstDay).inDays <=
              roundSpanDays)
        match,
  ];
}
