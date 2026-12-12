import '../../../core/data/competitions.dart';
import '../../../core/data/espn/espn_dtos.dart';
import '../../../core/data/espn/espn_mapper.dart';
import '../../../core/data/espn/espn_team_names.dart';
import '../domain/match_form.dart';
import 'summary_teams.dart';

/// La forme des deux équipes et leurs face-à-face, d'après [summary].
///
/// Un match illisible (date, scores, équipe) est oublié. Les face-à-face
/// sont remis du point de vue de l'équipe qui reçoit, quelle que soit
/// l'équipe choisie par ESPN.
MatchForm mapEspnForm(EspnSummaryDto summary) {
  final teams = espnSummaryTeams(summary);
  final homeId = teams.home?.id;
  final awayId = teams.away?.id;

  List<PastGame> lastFiveOf(String? teamId) => [
    for (final games in summary.lastFiveGames ?? const <EspnTeamGamesDto>[])
      if (teamId != null && games.team?.id == teamId)
        for (final game in games.events ?? const <EspnPastGameDto>[])
          ?_pastGame(game, teamId, game.opponent),
  ];

  return MatchForm(
    home: lastFiveOf(homeId),
    away: lastFiveOf(awayId),
    headToHead: [
      // ESPN donne la liste une seule fois, vue par l'une des deux équipes.
      for (final games
          in summary.headToHeadGames?.take(1) ?? const <EspnTeamGamesDto>[])
        if (homeId != null &&
            (games.team?.id == homeId || games.team?.id == awayId))
          for (final game in games.events ?? const <EspnPastGameDto>[])
            ?_pastGame(game, homeId, teams.away),
    ],
  );
}

/// [game] vu par l'équipe [teamId], contre [opponent].
PastGame? _pastGame(
  EspnPastGameDto game,
  String teamId,
  EspnTeamDto? opponent,
) {
  final kickoffUtc = parseEspnDate(game.gameDate);
  final homeScore = parseEspnScore(game.homeTeamScore);
  final awayScore = parseEspnScore(game.awayTeamScore);
  final team = mapEspnTeam(opponent, espnAllTeamLabels);
  final atHome = game.homeTeamId == teamId;
  if (kickoffUtc == null ||
      homeScore == null ||
      awayScore == null ||
      team == null ||
      (!atHome && game.awayTeamId != teamId)) {
    return null;
  }
  return PastGame(
    kickoffUtc: kickoffUtc,
    opponent: team,
    atHome: atHome,
    score: atHome ? homeScore : awayScore,
    opponentScore: atHome ? awayScore : homeScore,
    competition: _competitionName(game.links),
  );
}

/// Le nom court de la compétition, lu dans l'adresse d'un lien ESPN
/// (`…/league/270559` → `'TOP 14'`).
String? _competitionName(List<EspnLinkDto>? links) {
  final href = links?.firstOrNull?.href;
  final id = href == null ? null : _leagueId.firstMatch(href)?.group(1);
  return id == null ? null : competitionById(id)?.shortName;
}

final _leagueId = RegExp(r'/league/(\d+)');
