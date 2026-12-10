import 'dart:convert';
import 'dart:io';

import 'package:rugby_box/core/data/espn/espn_data_source.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';

/// Lit une réponse ESPN enregistrée dans `test/fixtures/espn/`.
Future<Map<String, dynamic>> readEspnFixture(String file) async {
  final text = await File('test/fixtures/espn/$file').readAsString();
  return jsonDecode(text) as Map<String, dynamic>;
}

/// Id ESPN du Top 14 : la seule ligue à qui les fausses sources répondent
/// par défaut. Les autres compétitions suivies reçoivent des réponses
/// vides, sinon chaque match apparaîtrait une fois par compétition.
const fixtureLeague = '270559';

/// Scoreboard et classement vides, pour les ligues qu'une source ignore.
const emptyScoreboard = EspnScoreboardDto(events: []);
const emptyStandings = EspnStandingsDto(children: []);

/// Fausse source qui rend toujours les mêmes fichiers, quel que soit le
/// jour demandé, pour la ligue [league] (toutes si `null`).
class const FixtureDataSource({
  required final String scoreboardFile,
  required final String standingsFile,
  final String? league = fixtureLeague,
}) implements EspnDataSource {
  @override
  Future<EspnScoreboardDto> fetchScoreboard(
    String leagueId,
    DateTime day,
  ) async => league != null && leagueId != league
      ? emptyScoreboard
      : EspnScoreboardDto.fromJson(await readEspnFixture(scoreboardFile));

  @override
  Future<EspnStandingsDto> fetchStandings(String leagueId, int season) async =>
      league != null && leagueId != league
      ? emptyStandings
      : EspnStandingsDto.fromJson(await readEspnFixture(standingsFile));
}
