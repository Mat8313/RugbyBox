import 'dart:async';

import 'package:rugby_box/core/data/espn/espn_data_source.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';

import 'fixture_data_source.dart';

/// Source qui ne répond jamais (chargement infini) ou lève [error].
class const StuckDataSource([final Object? error]) implements EspnDataSource {
  Future<Never> _answer() =>
      error == null ? Completer<Never>().future : Future.error(error!);

  @override
  Future<EspnScoreboardDto> fetchScoreboard(String leagueId, DateTime day) =>
      _answer();

  @override
  Future<EspnStandingsDto> fetchStandings(String leagueId, int season) =>
      _answer();
}

/// Source qui rend des réponses déjà chargées en mémoire : dans un test
/// widget, le chargement ne dépend plus que de microtâches.
///
/// Répond pour [league] seulement (toutes les ligues si `null`).
class const MemoryDataSource(
  final EspnScoreboardDto scoreboard,
  final EspnStandingsDto standings, {
  final String? league = fixtureLeague,
}) implements EspnDataSource {
  bool _answers(String leagueId) => league == null || leagueId == league;

  @override
  Future<EspnScoreboardDto> fetchScoreboard(String leagueId, DateTime day) =>
      Future.value(_answers(leagueId) ? scoreboard : emptyScoreboard);

  @override
  Future<EspnStandingsDto> fetchStandings(String leagueId, int season) =>
      Future.value(_answers(leagueId) ? standings : emptyStandings);
}
