import '../../../core/data/competitions.dart';
import '../../../core/data/espn/espn_data_source.dart';
import '../../../core/data/espn/espn_dtos.dart';
import '../../../core/data/espn/espn_team_names.dart';
import '../../../core/time/paris_time.dart';

/// L'id du match du favori dans la démo.
const demoFavoriteMatchId = 'demo-favori';

/// Les données de la visite guidée : une journée de Top 14 inventée autour
/// de l'heure [now], pleine quel que soit le jour réel.
///
/// - le favori [favoriteId] reçoit, en direct ;
/// - un autre match sur le même créneau (le Multiplex) ;
/// - un match en direct seul sur son créneau (la page Direct) ;
/// - un match fini plus tôt, deux à venir dans la soirée ;
/// - la journée suivante complète, une semaine plus tard (les prochains
///   matchs et la forme de chaque club) ;
/// - un classement à 14 et une feuille de match pour chaque rencontre.
///
/// Que des vrais clubs (leurs écussons existent), ids ESPN compris : le
/// reste de l'app les traite comme les vraies données. Seul le Top 14
/// répond ; les autres compétitions sont vides.
///
/// [scoreTry] fait marquer le favori (essai transformé) : la prochaine
/// lecture rend le nouveau score, et le fil s'allonge.
class DemoEspnDataSource implements EspnDataSource, EspnSummarySource {
  DemoEspnDataSource({required this.favoriteId, required this.now}) {
    final clubs = espnTeamNames.keys.where((id) => id != favoriteId).toList();
    _others = clubs;
    final start = _roundTo5(now());
    final fav = start.subtract(const Duration(minutes: 25));
    final solo = start.subtract(const Duration(minutes: 55));
    final done = start.subtract(const Duration(hours: 3));
    final later = start.add(const Duration(hours: 2));
    // La journée suivante à une heure de match (14 h 30 / 16 h 30 à Paris
    // l'hiver), pas à l'heure où l'on regarde la visite.
    final next = DateTime.utc(start.year, start.month, start.day + 7, 13, 30);
    _nextRound = next;
    _matches = [
      _DemoMatch(
        demoFavoriteMatchId,
        favoriteId,
        clubs[0],
        fav,
        _DemoStatus.live,
      ),
      _DemoMatch('demo-multiplex', clubs[1], clubs[2], fav, _DemoStatus.live),
      _DemoMatch('demo-direct', clubs[3], clubs[4], solo, _DemoStatus.live),
      _DemoMatch('demo-fini', clubs[5], clubs[6], done, _DemoStatus.finished),
      _DemoMatch('demo-soir-1', clubs[7], clubs[8], later, _DemoStatus.planned),
      _DemoMatch(
        'demo-soir-2',
        clubs[9],
        clubs[10],
        later,
        _DemoStatus.planned,
      ),
      // La journée suivante : les 14 clubs, le favori en déplacement.
      _DemoMatch('demo-j2-1', clubs[11], favoriteId, next, _DemoStatus.planned),
      _DemoMatch('demo-j2-2', clubs[0], clubs[12], next, _DemoStatus.planned),
      for (final i in _count(5))
        _DemoMatch(
          'demo-j2-${i + 3}',
          clubs[1 + 2 * i],
          clubs[2 + 2 * i],
          next.add(Duration(hours: i.isEven ? 0 : 2)),
          _DemoStatus.planned,
        ),
    ];
    _events[demoFavoriteMatchId] = [
      (minute: 4, home: true, kind: 'penalty goal'),
      (minute: 11, home: false, kind: 'penalty goal'),
      (minute: 17, home: true, kind: 'try'),
      (minute: 18, home: true, kind: 'conversion'),
      (minute: 22, home: false, kind: 'penalty goal'),
    ];
    _events['demo-multiplex'] = [
      (minute: 8, home: false, kind: 'try'),
      (minute: 9, home: false, kind: 'conversion'),
      (minute: 19, home: true, kind: 'penalty goal'),
    ];
    _events['demo-direct'] = [
      (minute: 6, home: true, kind: 'try'),
      (minute: 7, home: true, kind: 'conversion'),
      (minute: 21, home: false, kind: 'try'),
      (minute: 33, home: true, kind: 'yellow card'),
      (minute: 38, home: true, kind: 'penalty goal'),
      (minute: 44, home: false, kind: 'try'),
      (minute: 45, home: false, kind: 'conversion'),
      (minute: 51, home: true, kind: 'try'),
    ];
    _events['demo-fini'] = [
      (minute: 3, home: true, kind: 'penalty goal'),
      (minute: 15, home: false, kind: 'try'),
      (minute: 16, home: false, kind: 'conversion'),
      (minute: 29, home: true, kind: 'try'),
      (minute: 30, home: true, kind: 'conversion'),
      (minute: 52, home: true, kind: 'penalty goal'),
      (minute: 61, home: false, kind: 'penalty goal'),
      (minute: 74, home: true, kind: 'try'),
      (minute: 75, home: true, kind: 'conversion'),
      (minute: 79, home: false, kind: 'drop goal'),
    ];
  }

  /// Le club favori, qui reçoit en direct.
  final String favoriteId;

  /// L'horloge : toutes les heures de la démo en partent.
  final DateTime Function() now;

  late final List<String> _others;
  late final List<_DemoMatch> _matches;
  late final DateTime _nextRound;
  final _events = <String, List<_DemoEvent>>{};

  static const _league = '270559';

  /// Fait marquer un essai transformé au favori, quelques minutes après le
  /// dernier événement de son match.
  void scoreTry() {
    final events = _events[demoFavoriteMatchId]!;
    final minute = events.last.minute + 4;
    events
      ..add((minute: minute, home: true, kind: 'try'))
      ..add((minute: minute + 1, home: true, kind: 'conversion'));
  }

  @override
  Future<EspnScoreboardDto> fetchScoreboard(
    String leagueId,
    DateTime day,
  ) async {
    if (leagueId != _league) return const EspnScoreboardDto(events: []);
    return EspnScoreboardDto.fromJson({
      'events': [
        for (final match in _matches)
          if (_dayOf(match) == day) _eventJson(match),
      ],
    });
  }

  @override
  Future<EspnStandingsDto> fetchStandings(String leagueId, int season) async {
    if (leagueId != _league) return const EspnStandingsDto(children: []);
    // Le favori troisième, les autres dans l'ordre de la table des clubs.
    final order = [..._others.take(2), favoriteId, ..._others.skip(2)];
    return EspnStandingsDto.fromJson({
      'children': [
        {
          'name': 'Top 14',
          'standings': {
            'entries': [
              for (final (i, id) in order.indexed) _standingJson(id, i),
            ],
          },
        },
      ],
    });
  }

  @override
  Future<EspnSummaryDto> fetchSummary(String leagueId, String eventId) async {
    final match = _matches.where((m) => m.id == eventId).firstOrNull;
    if (match == null) return EspnSummaryDto.fromJson(const {});
    final (home, away) = _score(match);
    final events = _events[match.id] ?? const <_DemoEvent>[];
    var runningHome = 0;
    var runningAway = 0;
    return EspnSummaryDto.fromJson({
      'header': {
        'competitions': [
          {
            'status': {'type': _typeJson(match)},
            'competitors': [
              _competitorJson(match.homeId, 'home', home),
              _competitorJson(match.awayId, 'away', away),
            ],
            'details': [
              for (final event in events)
                () {
                  final points = _points[event.kind]!;
                  if (event.home) {
                    runningHome += points;
                  } else {
                    runningAway += points;
                  }
                  final teamId = event.home ? match.homeId : match.awayId;
                  return {
                    'type': {'id': event.kind, 'text': event.kind},
                    'clock': {'displayValue': "${event.minute}'"},
                    'team': {'id': teamId},
                    'participants': [
                      {
                        'athlete': {
                          'displayName': _player(teamId, _scorerNumber(event)),
                        },
                      },
                    ],
                    'homeScore': runningHome,
                    'awayScore': runningAway,
                  };
                }(),
            ],
          },
        ],
      },
      'rosters': [
        _rosterJson(match.homeId, 'home'),
        _rosterJson(match.awayId, 'away'),
      ],
      'lastFiveGames': [
        _lastFiveJson(match.homeId, match.kickoffUtc),
        _lastFiveJson(match.awayId, match.kickoffUtc),
      ],
      'headToHeadGames': [
        {
          'team': _teamJson(match.homeId),
          'events': [
            for (final year in _count(3, from: 1))
              _pastGameJson(
                date: match.kickoffUtc.subtract(Duration(days: 365 * year)),
                homeId: year.isOdd ? match.awayId : match.homeId,
                awayId: year.isOdd ? match.homeId : match.awayId,
                homeScore: 18 + 3 * year,
                awayScore: 13 + 5 * (year % 2),
                opponentId: match.awayId,
              ),
          ],
        },
      ],
    });
  }

  /// Le score d'un match : la somme de ses événements (0 - 0 avant).
  (int, int) _score(_DemoMatch match) {
    var home = 0;
    var away = 0;
    for (final event in _events[match.id] ?? const <_DemoEvent>[]) {
      if (event.home) {
        home += _points[event.kind]!;
      } else {
        away += _points[event.kind]!;
      }
    }
    return (home, away);
  }

  Map<String, Object?> _eventJson(_DemoMatch match) {
    final (home, away) = _score(match);
    return {
      'id': match.id,
      'date': match.kickoffUtc.toIso8601String(),
      'status': {'type': _typeJson(match)},
      'competitions': [
        {
          'competitors': [
            _competitorJson(match.homeId, 'home', home),
            _competitorJson(match.awayId, 'away', away),
          ],
        },
      ],
    };
  }

  Map<String, Object?> _competitorJson(String id, String side, int score) => {
    'homeAway': side,
    // Pas de score avant le coup d'envoi, comme chez ESPN.
    'score': '$score',
    'team': _teamJson(id),
  };

  Map<String, Object?> _teamJson(String id) => {
    'id': id,
    'displayName': espnTeamNames[id]!.name,
  };

  Map<String, Object?> _typeJson(_DemoMatch match) => switch (match.status) {
    _DemoStatus.planned => {
      'name': 'STATUS_SCHEDULED',
      'state': 'pre',
      'completed': false,
    },
    _DemoStatus.live => {
      // Après la 40e minute, c'est la seconde période.
      'name': (_events[match.id]?.lastOrNull?.minute ?? 0) > 40
          ? 'STATUS_SECOND_HALF'
          : 'STATUS_FIRST_HALF',
      'state': 'in',
      'completed': false,
    },
    _DemoStatus.finished => {
      'name': 'STATUS_FINAL',
      'state': 'post',
      'completed': true,
    },
  };

  /// La ligne [rank] (0 = premier) du classement : des bilans qui
  /// descendent avec le rang, après 11 journées.
  Map<String, Object?> _standingJson(String id, int rank) {
    final won = 10 - (rank * 9) ~/ 13;
    // Un nul seulement s'il reste au moins deux défaites : sinon il
    // ferait passer ce club devant le précédent.
    final drawn = rank % 4 == 1 && 11 - won >= 2 ? 1 : 0;
    final lost = 11 - won - drawn;
    final tryBonus = (won / 3).floor();
    final losingBonus = (lost / 3).ceil();
    final pointsFor = 300 - rank * 9;
    final pointsAgainst = 180 + rank * 8;
    return {
      'team': _teamJson(id),
      'stats': [
        for (final (name, value) in [
          ('rank', rank + 1),
          ('gamesWon', won),
          ('gamesDrawn', drawn),
          ('gamesLost', lost),
          ('pointsFor', pointsFor),
          ('pointsAgainst', pointsAgainst),
          ('triesFor', pointsFor ~/ 8),
          ('triesAgainst', pointsAgainst ~/ 8),
          ('bonusPointsTry', tryBonus),
          ('bonusPointsLosing', losingBonus),
          ('points', 4 * won + 2 * drawn + tryBonus + losingBonus),
        ])
          {'name': name, 'value': value.toDouble()},
      ],
    };
  }

  /// 23 joueurs inventés, différents d'un club à l'autre.
  Map<String, Object?> _rosterJson(String teamId, String side) => {
    'homeAway': side,
    'team': _teamJson(teamId),
    'roster': [
      for (final number in _count(23, from: 1))
        {
          'jersey': '$number',
          'athlete': {
            'displayName': _player(teamId, number),
            'lastName': _player(teamId, number).split(' ').last,
          },
        },
    ],
  };

  /// Le maillot de l'auteur d'un événement, toujours sur la feuille de
  /// match : le n° 10 au pied, un trois-quarts (11 à 15) pour un essai, un
  /// titulaire pour un carton.
  static int _scorerNumber(_DemoEvent event) => switch (event.kind) {
    'try' => 11 + event.minute % 5,
    'yellow card' || 'red card' => 1 + event.minute % 15,
    _ => 10,
  };

  /// Un nom de joueur inventé, toujours le même pour un club et un numéro.
  String _player(String teamId, int number) {
    final seed = int.parse(teamId) + number * 7;
    return '${_firstNames[seed % _firstNames.length]} '
        '${_lastNames[(seed ~/ 3) % _lastNames.length]}';
  }

  /// Les cinq derniers matchs de [teamId], une semaine d'écart, avant
  /// [before] : trois victoires, deux défaites, contre d'autres clubs.
  Map<String, Object?> _lastFiveJson(String teamId, DateTime before) {
    final opponents = espnTeamNames.keys.where((id) => id != teamId).toList();
    final offset = int.parse(teamId) % opponents.length;
    return {
      'team': _teamJson(teamId),
      'events': [
        for (final week in _count(5, from: 1))
          () {
            final opponent = opponents[(offset + week) % opponents.length];
            final atHome = week.isOdd;
            final won = week != 2 && week != 5;
            final (mine, theirs) = won ? (27 - week, 16 + week) : (15, 22);
            return _pastGameJson(
              date: before.subtract(Duration(days: 7 * week)),
              homeId: atHome ? teamId : opponent,
              awayId: atHome ? opponent : teamId,
              homeScore: atHome ? mine : theirs,
              awayScore: atHome ? theirs : mine,
              opponentId: opponent,
            );
          }(),
      ],
    };
  }

  Map<String, Object?> _pastGameJson({
    required DateTime date,
    required String homeId,
    required String awayId,
    required int homeScore,
    required int awayScore,
    required String opponentId,
  }) => {
    'gameDate': date.toIso8601String(),
    'homeTeamId': homeId,
    'awayTeamId': awayId,
    'homeTeamScore': '$homeScore',
    'awayTeamScore': '$awayScore',
    'opponent': _teamJson(opponentId),
    'links': [
      {'href': 'https://www.espn.com/rugby/match/_/league/${top14.id}'},
    ],
  };

  /// Le jour d'un match. Ceux d'aujourd'hui y restent même juste après
  /// minuit, quand leur coup d'envoi (25 min, 3 h plus tôt…) tombe la
  /// veille : sinon la visite montrerait « pas de match aujourd'hui ».
  DateTime _dayOf(_DemoMatch match) => match.kickoffUtc.isBefore(_nextRound)
      ? parisDay(now())
      : parisDay(match.kickoffUtc);

  static DateTime _roundTo5(DateTime t) =>
      DateTime.utc(t.year, t.month, t.day, t.hour, t.minute - t.minute % 5);

  static const _points = {
    'try': 5,
    'conversion': 2,
    'penalty goal': 3,
    'drop goal': 3,
    'penalty try': 7,
    'yellow card': 0,
    'red card': 0,
  };

  static const _firstNames = [
    'Antoine',
    'Romain',
    'Thomas',
    'Louis',
    'Hugo',
    'Mathis',
    'Julien',
    'Maxime',
    'Baptiste',
    'Théo',
    'Gaël',
    'Yoann',
  ];

  static const _lastNames = [
    'Martin',
    'Lafont',
    'Garcia',
    'Bernard',
    'Roux',
    'Fabre',
    'Mercier',
    'Dupuy',
    'Laporte',
    'Castel',
    'Moreau',
    'Delmas',
    'Vidal',
    'Sarda',
    'Rives',
    'Barrière',
    'Cazals',
  ];
}

typedef _DemoEvent = ({int minute, bool home, String kind});

enum _DemoStatus { planned, live, finished }

class const _DemoMatch(
  final String id,
  final String homeId,
  final String awayId,
  final DateTime kickoffUtc,
  final _DemoStatus status,
);

/// Les [count] entiers qui suivent [from], dans l'ordre. Plutôt qu'une
/// boucle `for (var i = …; i++)` : une suite toujours finie, qu'aucune
/// mutation ne change en liste sans fin (un `i--` faisait exploser la
/// mémoire des tests de mutation).
Iterable<int> _count(int count, {int from = 0}) =>
    Iterable.generate(count, (i) => from + i);
