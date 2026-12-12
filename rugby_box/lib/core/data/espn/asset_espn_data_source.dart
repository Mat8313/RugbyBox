import 'dart:convert';

import 'package:flutter/services.dart';

import 'espn_data_source.dart';
import 'espn_dtos.dart';

/// Source fictive : rend des réponses ESPN enregistrées, embarquées dans
/// l'app (`assets/mock/espn/`), quel que soit le jour. Seul le Top 14
/// répond : les autres ligues sont vides, sinon chaque match apparaîtrait
/// une fois par compétition suivie.
///
/// Sert au mode « données fictives » (`AppConfig.useMockData`), pour
/// développer sans réseau et toujours avec les mêmes matchs.
class const AssetEspnDataSource({
  /// D'où lire les fichiers : `rootBundle` dans l'app.
  required final AssetBundle bundle,
}) implements EspnDataSource, EspnSummarySource {
  static const _folder = 'assets/mock/espn';
  static const _scoreboardFile = 'scoreboard_top14_2026-09-26_17-45.json';
  static const _standingsFile = 'standings_top14_2027.json';
  static const _summaryFile = 'summary_604385.json';
  static const _league = '270559';

  @override
  Future<EspnScoreboardDto> fetchScoreboard(
    String leagueId,
    DateTime day,
  ) async => leagueId == _league
      ? EspnScoreboardDto.fromJson(await _readJson(_scoreboardFile))
      : const EspnScoreboardDto(events: []);

  @override
  Future<EspnStandingsDto> fetchStandings(String leagueId, int season) async =>
      leagueId == _league
      ? EspnStandingsDto.fromJson(await _readJson(_standingsFile))
      : const EspnStandingsDto(children: []);

  /// La feuille de Toulon – Vannes, pour n'importe quel match.
  @override
  Future<EspnSummaryDto> fetchSummary(String leagueId, String eventId) async =>
      EspnSummaryDto.fromJson(await _readJson(_summaryFile));

  /// Lit le fichier [file] de [_folder] et le décode en JSON.
  Future<Map<String, dynamic>> _readJson(String file) async {
    final text = await bundle.loadString('$_folder/$file');
    return jsonDecode(text) as Map<String, dynamic>;
  }
}
