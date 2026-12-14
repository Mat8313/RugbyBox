import '../../../core/domain/competition.dart';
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

/// La prochaine journée d'une compétition.
typedef CompetitionRound = ({Competition competition, List<Match> matches});

/// Les prochaines journées, une par compétition, et celle à montrer
/// d'abord ([start], un index dans [rounds]).
typedef NextRounds = ({List<CompetitionRound> rounds, int start});

/// La prochaine journée de chaque compétition de [order] qui a un match
/// dans [upcoming], dans l'ordre de [order].
///
/// Chaque compétition a sa propre journée : une coupe le vendredi ne mange
/// pas le Top 14 du samedi. On commence par la journée où joue le favori,
/// sinon par celle qui commence le plus tôt.
NextRounds nextRounds(
  List<Match> upcoming,
  List<Competition> order, {
  required String favoriteId,
}) {
  final rounds = <CompetitionRound>[
    for (final competition in order)
      if (nextRound([
            for (final match in upcoming)
              if (match.competition.id == competition.id) match,
          ])
          case final matches when matches.isNotEmpty)
        (competition: competition, matches: matches),
  ];

  bool hasFavorite(CompetitionRound round) => round.matches.any(
    (m) => m.homeTeam.id == favoriteId || m.awayTeam.id == favoriteId,
  );
  final favorite = rounds.indexWhere(hasFavorite);
  if (favorite >= 0) return (rounds: rounds, start: favorite);

  var soonest = 0;
  for (var i = 1; i < rounds.length; i++) {
    if (rounds[i].matches.first.kickoffUtc.isBefore(
      rounds[soonest].matches.first.kickoffUtc,
    )) {
      soonest = i;
    }
  }
  return (rounds: rounds, start: soonest);
}
