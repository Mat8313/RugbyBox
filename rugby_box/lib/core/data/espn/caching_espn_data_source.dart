import 'package:logging/logging.dart';

import '../../storage/json_store.dart';
import 'espn_data_source.dart';
import 'espn_dtos.dart';
import 'espn_mapper.dart';

final _log = Logger('CachingEspnDataSource');

/// Nom du document qui garde le classement de [leagueId] pour [season]
/// (`classement_270559_2027.json`).
String cachedStandingsName(String leagueId, int season) =>
    'classement_${leagueId}_$season';

/// Enveloppe une source ESPN et garde le dernier classement valide sur la
/// carte SD, pour le ressortir quand ESPN ne répond pas.
///
/// Sans classement, le mapper ne sait pas quelles équipes sont du Top 14 et
/// rejette tous les matchs : une box redémarrée sans réseau n'afficherait
/// rien. Le scoreboard, lui, n'est pas gardé : un score d'hier présenté
/// comme celui du jour tromperait.
class const CachingEspnDataSource({
  required final EspnDataSource inner,
  required final JsonStore store,
}) implements EspnDataSource {
  @override
  Future<EspnScoreboardDto> fetchScoreboard(String leagueId, DateTime day) =>
      inner.fetchScoreboard(leagueId, day);

  @override
  Future<EspnStandingsDto> fetchStandings(String leagueId, int season) async {
    final name = cachedStandingsName(leagueId, season);
    try {
      final fresh = await inner.fetchStandings(leagueId, season);
      if (collectEspnTeamIds(fresh).isNotEmpty) {
        await _save(name, fresh);
        return fresh;
      }
      // Sans équipe : saison pas encore publiée, ou ESPN qui ne publie plus
      // (vu le 19/12). Le bon classement gardé passe avant ; sans lui, on
      // rend la réponse vide et le repository tranche.
      final saved = await _load(name);
      if (saved == null) return fresh;
      _log.info('ESPN rend un classement $season vide : relu sur la carte');
      return saved;
    } on Exception {
      final saved = await _load(name);
      if (saved == null) rethrow;
      _log.info('ESPN injoignable : classement $season relu sur la carte');
      return saved;
    }
  }

  /// Écrit [standings] ; un échec est noté mais ne coûte pas la réponse.
  Future<void> _save(String name, EspnStandingsDto standings) async {
    try {
      await store.write(name, standings.toJson());
    } on Exception catch (error) {
      _log.warning('Classement non gardé sur la carte', error);
    }
  }

  /// Le classement gardé sous [name], ou `null` s'il manque ou est abîmé.
  Future<EspnStandingsDto?> _load(String name) async {
    final json = await store.read(name);
    if (json is! Map<String, dynamic>) return null;
    try {
      return EspnStandingsDto.fromJson(json);
    } on TypeError {
      return null; // forme inattendue : comme s'il n'y avait rien
    }
  }
}
