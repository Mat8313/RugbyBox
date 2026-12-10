import 'package:logging/logging.dart';

import '../domain/competition.dart';
import '../domain/match.dart';
import '../domain/standing_row.dart';
import 'espn/espn_data_source.dart';
import 'espn/espn_dtos.dart';
import 'espn/espn_mapper.dart';
import 'espn/espn_team_names.dart';
import 'retry_schedule.dart';

/// Carnet de bord du repository. Il écrit seulement : c'est `bootstrap()`
/// qui décide où vont les lignes.
final _log = Logger('RugbyRepository');

/// Aucun classement disponible pour [season], ni frais ni en cache.
///
/// Situation prévue (ESPN en panne, saison pas encore publiée) : l'appelant
/// réessaie plus tard.
class const StandingsUnavailableException(final int season)
    implements Exception {
  @override
  String toString() => 'Classement $season indisponible, et aucun en cache';
}

/// Décide quoi demander à ESPN, traduit avec le mapper, et se souvient du
/// dernier classement valide de chaque saison.
class RugbyRepository({
  required final EspnDataSource dataSource,
  required final Competition competition,

  /// Horloge UTC, remplaçable dans les tests.
  final DateTime Function() now = _systemNowUtc,
}) {
  /// Délais entre deux réessais du classement après une fin de match :
  /// ESPN ne le met pas toujours à jour tout de suite.
  static const retryDelays = [
    Duration(minutes: 1),
    Duration(minutes: 2),
    Duration(minutes: 5),
    Duration(minutes: 15),
    Duration(minutes: 30),
  ];

  /// Délai avant de redemander une saison qu'ESPN n'a pas encore publiée.
  static const unpublishedSeasonDelay = Duration(hours: 1);

  /// Dernier classement valide, par saison (année de fin).
  final Map<int, EspnStandingsDto> _standingsBySeason = {};

  /// Saisons introuvables chez ESPN, et heure à partir de laquelle on peut
  /// les redemander.
  final Map<int, DateTime> _unpublishedUntilUtc = {};

  /// Statut de chaque match (par `Match.id`) au dernier appel.
  final Map<String, MatchStatus> _lastStatusById = {};

  /// Rejets déjà notés (le message complet sert de clé) : un même rejet
  /// revient à chaque appel, on ne le note qu'une fois.
  final Set<String> _loggedRejections = {};

  final RetrySchedule _retries = RetrySchedule(retryDelays);

  DateTime? _lastSuccessUtc;
  bool _isUsingPreviousSeason = false;

  /// Heure UTC du dernier appel réussi (« Mis à jour il y a X min »).
  DateTime? get lastSuccessUtc => _lastSuccessUtc;

  /// Vrai si le dernier appel a dû se contenter du classement de la saison
  /// précédente (en août, avant qu'ESPN publie le nouveau).
  bool get isUsingPreviousSeason => _isUsingPreviousSeason;

  /// Les matchs de la compétition pour la journée [day].
  ///
  /// Sans classement de la saison, les matchs passent sans filtre
  /// anti-fantôme. Lève l'exception de la source si le scoreboard est
  /// inaccessible.
  Future<List<Match>> fetchMatches(DateTime day) async {
    final season = competition.seasonOf(day);
    final nowUtc = now(); // une seule lecture par appel : heures cohérentes
    final hasTable = competition.format.hasTable;

    if (hasTable && !_standingsBySeason.containsKey(season)) {
      await _tryStandings(season, nowUtc);
    }

    // Seul le classement de la saison filtre : celui de l'an passé
    // cacherait les promus et les nouveaux qualifiés des coupes.
    final current = _standingsBySeason[season];
    final mapper = EspnMatchMapper(
      competition: competition,
      teamNames: espnAllTeamLabels,
      validTeamIds: current == null ? null : collectEspnTeamIds(current),
    );
    final scoreboard = await dataSource.fetchScoreboard(competition.id, day);
    final result = mapper.mapScoreboard(scoreboard);
    _logRejections(result.rejections, 'match');

    // Un match vient de finir : le classement a changé.
    if (_detectNewlyFinished(result.matches) && hasTable) {
      await _tryStandings(season, nowUtc);
      _retries.start(nowUtc);
    } else if (hasTable && _retries.isDue(nowUtc)) {
      await _tryStandings(season, nowUtc);
      _retries.advance(nowUtc);
    }

    _isUsingPreviousSeason =
        hasTable && !_standingsBySeason.containsKey(season);
    _lastSuccessUtc = nowUtc;
    return result.matches;
  }

  /// Rafraîchit le classement sans jamais faire échouer les matchs.
  Future<void> _tryStandings(int season, DateTime nowUtc) async {
    try {
      await _standingsWithFallback(season, nowUtc);
    } on StandingsUnavailableException {
      // Pas de classement : les matchs passent sans filtre.
    }
  }

  /// Le classement de la saison de [day], trié par poule puis du 1er au
  /// dernier.
  ///
  /// Se contente du cache s'il existe : c'est [fetchMatches] qui le
  /// rafraîchit quand un match se termine. Lève une
  /// [StandingsUnavailableException] si aucun classement n'est disponible.
  Future<List<StandingRow>> fetchStandings(DateTime day) async {
    if (!competition.format.hasTable) return const [];
    final season = competition.seasonOf(day);
    final nowUtc = now();

    final standings =
        _standingsBySeason[season] ??
        await _standingsWithFallback(season, nowUtc);

    // Avec le repli, ce DTO est celui de la saison précédente : on recalcule
    // le drapeau ici, sans se fier à la valeur laissée par un autre appel.
    _isUsingPreviousSeason = !_standingsBySeason.containsKey(season);
    // Des poules de l'an passé ne disent rien : les qualifiés changent.
    // Seul un championnat garde son ancien classement en attendant.
    if (_isUsingPreviousSeason &&
        competition.format == CompetitionFormat.pools) {
      return const [];
    }
    final shownSeason = _isUsingPreviousSeason ? season - 1 : season;

    final result = EspnStandingsMapper(
      teamNames: espnAllTeamLabels,
      season: shownSeason,
    ).mapStandings(standings);
    _logRejections(result.rejections, 'club du classement');

    // Le rang d'ESPN est celui de la poule : on trie par poule d'abord.
    return result.rows..sort(
      (a, b) => switch ((a.group ?? '').compareTo(b.group ?? '')) {
        0 => a.rank.compareTo(b.rank),
        final byGroup => byGroup,
      },
    );
  }

  /// Une ligne `warning` par élément écarté : chacun manque à l'écran.
  ///
  /// [what] dit ce qui a été écarté (« match », « club du classement »).
  void _logRejections(List<EspnRejection> rejections, String what) {
    for (final rejection in rejections) {
      final message = '$what ${rejection.id} écarté : ${rejection.reason}';
      if (_loggedRejections.add(message)) {
        _log.warning(message);
      }
    }
  }

  /// Vrai si un match de [matches] est passé de `inProgress` à `finished`
  /// depuis le dernier appel. Met la mémoire à jour au passage.
  bool _detectNewlyFinished(List<Match> matches) {
    var newlyFinished = false;
    for (final match in matches) {
      final before = _lastStatusById[match.id];
      if (before == MatchStatus.inProgress &&
          match.status == MatchStatus.finished) {
        newlyFinished = true;
      }
      _lastStatusById[match.id] = match.status;
    }
    return newlyFinished;
  }

  /// Le classement de [season], sinon celui de la saison précédente.
  ///
  /// Une saison introuvable n'est redemandée qu'après
  /// [unpublishedSeasonDelay], pour ne pas solliciter ESPN pour rien.
  Future<EspnStandingsDto> _standingsWithFallback(
    int season,
    DateTime nowUtc,
  ) async {
    final until = _unpublishedUntilUtc[season];
    final mayAsk = until == null || !nowUtc.isBefore(until);
    if (mayAsk) {
      try {
        final standings = await _refreshStandings(season);
        _unpublishedUntilUtc.remove(season);
        return standings;
      } on StandingsUnavailableException {
        // Saison pas publiée, ou panne : on ne le sait pas encore.
      }
    }

    final EspnStandingsDto previous;
    try {
      previous =
          _standingsBySeason[season - 1] ?? await _refreshStandings(season - 1);
    } on StandingsUnavailableException {
      // Les deux manquent : sans doute une panne, on ne marque rien.
      throw StandingsUnavailableException(season);
    }

    // La saison précédente a répondu : ESPN est joignable, la nouvelle
    // manque vraiment.
    if (mayAsk) {
      _unpublishedUntilUtc[season] = nowUtc.add(unpublishedSeasonDelay);
    }
    return previous;
  }

  /// Redemande le classement de [season] et le garde s'il est valide. En
  /// cas d'échec, rend l'ancien ; sans ancien, lève une
  /// [StandingsUnavailableException].
  Future<EspnStandingsDto> _refreshStandings(int season) async {
    try {
      final fresh = await dataSource.fetchStandings(competition.id, season);
      if (collectEspnTeamIds(fresh).isNotEmpty) {
        _standingsBySeason[season] = fresh;
        return fresh;
      }
    } on Exception catch (error) {
      // Panne prévue (réseau, JSON illisible) : on se rabat sur le cache.
      _log.info(
        "Classement $season injoignable, repli sur le cache s'il existe",
        error,
      );
    }

    return _standingsBySeason[season] ??
        (throw StandingsUnavailableException(season));
  }
}

DateTime _systemNowUtc() => DateTime.now().toUtc();
