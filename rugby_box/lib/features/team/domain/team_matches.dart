import '../../../core/domain/match.dart';

bool _plays(Match match, String teamId) =>
    match.homeTeam.id == teamId || match.awayTeam.id == teamId;

/// Les prochains matchs de [teamId] : ceux du jour pas encore finis, puis
/// ceux des jours suivants, dans l'ordre. Ni reportés ni annulés.
List<Match> teamNextMatches(
  List<Match> today,
  List<Match> upcoming,
  String teamId,
) => [
  for (final match in [...today, ...upcoming])
    if (_plays(match, teamId) &&
        (match.status == MatchStatus.planned ||
            match.status == MatchStatus.inProgress))
      match,
];

/// Le match dont le résumé ESPN donne la forme de [teamId] (ses 5 derniers
/// matchs) : son match du jour, même fini, sinon son prochain. `null` sans
/// match en vue.
Match? teamFormMatch(List<Match> today, List<Match> upcoming, String teamId) =>
    [...today, ...upcoming].where((match) => _plays(match, teamId)).firstOrNull;
