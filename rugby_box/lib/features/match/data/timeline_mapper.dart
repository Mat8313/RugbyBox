import '../../../core/data/espn/espn_dtos.dart';
import '../domain/match_event.dart';

/// Les types d'événements d'ESPN (`details[].type.text`) qu'on garde.
const _kinds = {
  'try': MatchEventKind.tryScored,
  'conversion': MatchEventKind.conversion,
  'penalty goal': MatchEventKind.penaltyGoal,
  'drop goal': MatchEventKind.dropGoal,
  'penalty try': MatchEventKind.penaltyTry,
  'yellow card': MatchEventKind.yellowCard,
  'red card': MatchEventKind.redCard,
};

/// Le fil du match de [summary], dans l'ordre d'ESPN (celui du match).
///
/// Ne garde que les points et les cartons. Un événement sans minute, sans
/// équipe du match ou sans score est oublié : on ne saurait pas où le
/// placer.
List<MatchEvent> mapEspnTimeline(EspnSummaryDto summary) {
  final competition = summary.header?.competitions?.firstOrNull;
  final homeId = competition?.competitors
      ?.where((c) => c.homeAway == 'home')
      .firstOrNull
      ?.team
      ?.id;
  final awayId = competition?.competitors
      ?.where((c) => c.homeAway == 'away')
      .firstOrNull
      ?.team
      ?.id;

  MatchEvent? event(EspnDetailDto detail) {
    final kind = _kinds[detail.type?.text?.trim().toLowerCase()];
    final clock = detail.clock?.displayValue;
    final teamId = detail.team?.id;
    final homeScore = detail.homeScore;
    final awayScore = detail.awayScore;
    if (kind == null ||
        clock == null ||
        clock.isEmpty ||
        teamId == null ||
        (teamId != homeId && teamId != awayId) ||
        homeScore == null ||
        awayScore == null) {
      return null;
    }
    return MatchEvent(
      kind: kind,
      clock: clock,
      home: teamId == homeId,
      player: detail.participants?.firstOrNull?.athlete?.displayName,
      homeScore: homeScore.toInt(),
      awayScore: awayScore.toInt(),
    );
  }

  return [
    for (final detail in competition?.details ?? const <EspnDetailDto>[])
      ?event(detail),
  ];
}
