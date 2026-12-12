import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';
import 'package:rugby_box/core/data/espn/espn_mapper.dart';
import 'package:rugby_box/core/data/espn/espn_team_names.dart';
import 'package:rugby_box/core/domain/competition.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/team.dart';

void main() {
  group('mapEspnStatus', () {
    test('Un match reporté est reconnu comme tel (report en post)', () {
      const type = EspnTypeDto(
        name: 'STATUS_POSTPONED',
        state: 'post',
        completed: false,
      );

      expect(mapEspnStatus(type), MatchStatus.postponed);
    });

    test('Un match annulé est reconnu comme tel', () {
      const type = EspnTypeDto(
        name: 'STATUS_CANCELED',
        state: 'post',
        completed: false,
      );

      expect(mapEspnStatus(type), MatchStatus.canceled);
    });

    test('Un match prévu est reconnu comme tel', () {
      const type = EspnTypeDto(
        name: 'STATUS_UNKNOWN',
        state: 'pre',
        completed: false,
      );

      expect(mapEspnStatus(type), MatchStatus.planned);
    });

    test('Un match en cours est reconnu comme tel', () {
      const type = EspnTypeDto(
        name: 'STATUS_UNKNOWN',
        state: 'in',
        completed: false,
      );

      expect(mapEspnStatus(type), MatchStatus.inProgress);
    });

    test(
      'Un match passé et dit fini (completed: true) est reconnu comme tel',
      () {
        const type = EspnTypeDto(
          name: 'STATUS_UNKNOWN',
          state: 'post',
          completed: true,
        );

        expect(mapEspnStatus(type), MatchStatus.finished);
      },
    );

    test('Un match passé et dit non fini (completed: false) est rejeté', () {
      const type = EspnTypeDto(
        name: 'STATUS_UNKNOWN',
        state: 'post',
        completed: false,
      );

      expect(mapEspnStatus(type), isNull);
    });

    test('Un match passé et fin inconnu (completed: null) est rejeté', () {
      const type = EspnTypeDto(
        name: 'STATUS_UNKNOWN',
        state: 'post',
        completed: null,
      );

      expect(mapEspnStatus(type), isNull);
    });

    test('Un match avec des informations fausses sur son état est rejeté', () {
      const type = EspnTypeDto(
        name: 'STATUS_UNKNOWN',
        state: 'xyz',
        completed: true,
      );

      expect(mapEspnStatus(type), isNull);
    });

    test('Un match sans information sur son état est rejeté', () {
      expect(mapEspnStatus(null), isNull);
    });
  });

  group('parseEspnScore', () {
    test('Un score positif est valide', () {
      expect(parseEspnScore('40'), 40);
    });

    test('Un score de 0 est valide', () {
      expect(parseEspnScore('0'), 0);
    });

    test('Un score null est non valide (null)', () {
      expect(parseEspnScore(null), isNull);
    });

    test('Un score negatif est non valide (null)', () {
      expect(parseEspnScore('-3'), isNull);
    });

    test('Un score hors format (abc) est non valide (null)', () {
      expect(parseEspnScore('abc'), isNull);
    });

    test('Un score vide est non valide (null)', () {
      expect(parseEspnScore(''), isNull);
    });
  });

  group('parseEspnDate', () {
    test('Une date ESPN avec Z est lue en UTC', () {
      final date = parseEspnDate('2026-09-20T19:05Z');

      expect(date, DateTime.utc(2026, 9, 20, 19, 5));
      expect(date!.isUtc, true);
    });

    test('Une date avec décalage est convertie en UTC', () {
      expect(
        parseEspnDate('2026-09-20T21:05+02:00'),
        DateTime.utc(2026, 9, 20, 19, 5),
      );
    });

    test('Une date sans fuseau est refusée', () {
      expect(parseEspnDate('2026-09-20T19:05'), isNull);
    });

    test('Une date illisible est refusée', () {
      expect(parseEspnDate('samedi soir'), isNull);
    });

    test('Une date absente est refusée', () {
      expect(parseEspnDate(null), isNull);
    });
  });

  group('findEspnSide', () {
    test(
      'Équipe qui reçoit est bien à domicile et est la première dans la liste',
      () {
        const competitor1 = EspnCompetitorDto(
          homeAway: 'home',
          score: '0',
          team: null,
        );
        const competitor2 = EspnCompetitorDto(
          homeAway: 'away',
          score: '0',
          team: null,
        );
        const competitors = [competitor1, competitor2];
        expect(findEspnSide(competitors, 'home'), competitor1);
      },
    );

    test(
      'Équipe qui reçoit est bien à domicile et est la deuxième dans la liste',
      () {
        const competitor1 = EspnCompetitorDto(
          homeAway: 'away',
          score: '0',
          team: null,
        );
        const competitor2 = EspnCompetitorDto(
          homeAway: 'home',
          score: '0',
          team: null,
        );
        const competitors = [competitor1, competitor2];
        expect(findEspnSide(competitors, 'home'), competitor2);
      },
    );

    test('Deux équipes avec le même rôle sont rejetées (null)', () {
      const competitor1 = EspnCompetitorDto(
        homeAway: 'away',
        score: '0',
        team: null,
      );
      const competitor2 = EspnCompetitorDto(
        homeAway: 'away',
        score: '0',
        team: null,
      );
      const competitors = [competitor1, competitor2];
      expect(findEspnSide(competitors, 'away'), isNull);
    });

    test('Une des deux équipe sans rôle rend le match rejeté (null)', () {
      const competitor1 = EspnCompetitorDto(
        homeAway: null,
        score: '0',
        team: null,
      );
      const competitor2 = EspnCompetitorDto(
        homeAway: 'away',
        score: '0',
        team: null,
      );
      const competitors = [competitor1, competitor2];
      expect(findEspnSide(competitors, 'home'), isNull);
    });

    test('Une liste de compétiteurs absente donne null', () {
      expect(findEspnSide(null, 'away'), isNull);
    });
  });

  group('mapEspnTeam', () {
    const names = {'25986': (name: 'RC Toulon', shortName: 'RCT')};

    test('Une équipe connue prend les noms de la table, pas ceux d’ESPN', () {
      const dto = EspnTeamDto(id: '25986', displayName: 'Toulon');

      expect(
        mapEspnTeam(dto, names),
        const Team(id: '25986', name: 'RC Toulon', shortName: 'RCT'),
      );
    });

    test('Une équipe inconnue se replie sur displayName', () {
      const dto = EspnTeamDto(id: '289337', displayName: 'Vannes');

      expect(
        mapEspnTeam(dto, names),
        const Team(id: '289337', name: 'Vannes', shortName: 'VAN'),
      );
    });

    test('Un nom de moins de 3 lettres donne un nom court sans planter', () {
      const dto = EspnTeamDto(id: '1', displayName: 'Xv');

      expect(mapEspnTeam(dto, names)?.shortName, 'XV');
    });

    test('Une équipe sans id est rejetée', () {
      const dto = EspnTeamDto(id: null, displayName: 'Toulon');

      expect(mapEspnTeam(dto, names), isNull);
    });

    test('Une équipe inconnue sans displayName est rejetée', () {
      const dto = EspnTeamDto(id: '289337', displayName: null);

      expect(mapEspnTeam(dto, names), isNull);
    });

    test('Une équipe inconnue au displayName vide est rejetée', () {
      const dto = EspnTeamDto(id: '289337', displayName: '');

      expect(mapEspnTeam(dto, names), isNull);
    });

    test('Une équipe connue sans displayName reste valide', () {
      const dto = EspnTeamDto(id: '25986', displayName: null);

      expect(mapEspnTeam(dto, names)?.name, 'RC Toulon');
    });

    test('Une équipe absente est rejetée', () {
      expect(mapEspnTeam(null, names), isNull);
    });
  });
  group('collectEspnTeamIds', () {
    test('Réunit les ids de tous les groupes (poules)', () {
      const standings = EspnStandingsDto(
        children: [
          EspnStandingsGroupDto(
            standings: EspnStandingsTableDto(
              entries: [
                EspnStandingEntryDto(
                  team: EspnTeamDto(id: '25986', displayName: 'Toulon'),
                  stats: null,
                ),
              ],
            ),
          ),
          EspnStandingsGroupDto(
            standings: EspnStandingsTableDto(
              entries: [
                EspnStandingEntryDto(
                  team: EspnTeamDto(id: '289337', displayName: 'Vannes'),
                  stats: null,
                ),
              ],
            ),
          ),
        ],
      );

      expect(collectEspnTeamIds(standings), {'25986', '289337'});
    });

    test('Ignore les lignes sans équipe ou sans id', () {
      const standings = EspnStandingsDto(
        children: [
          EspnStandingsGroupDto(
            standings: EspnStandingsTableDto(
              entries: [
                EspnStandingEntryDto(team: null, stats: null),
                EspnStandingEntryDto(
                  team: EspnTeamDto(id: null, displayName: 'Sans id'),
                  stats: null,
                ),
                EspnStandingEntryDto(
                  team: EspnTeamDto(id: '25986', displayName: 'Toulon'),
                  stats: null,
                ),
              ],
            ),
          ),
          EspnStandingsGroupDto(standings: null),
        ],
      );

      expect(collectEspnTeamIds(standings), {'25986'});
    });

    test('Un classement absent donne un ensemble vide', () {
      expect(collectEspnTeamIds(null), isEmpty);
      expect(
        collectEspnTeamIds(const EspnStandingsDto(children: null)),
        isEmpty,
      );
    });
  });

  group('isEspnTeamInCompetition', () {
    const validTeamIds = {'25986', '289337'};

    test('Une équipe du classement est acceptée', () {
      const dto = EspnTeamDto(id: '25986', displayName: 'Toulon');

      expect(isEspnTeamInCompetition(dto, validTeamIds), isTrue);
    });

    test('Une équipe hors du classement est refusée, même au nom connu', () {
      const dto = EspnTeamDto(id: '126831', displayName: 'Bordeaux');

      expect(isEspnTeamInCompetition(dto, validTeamIds), isFalse);
    });

    test('Une équipe sans id, ou absente, est refusée', () {
      const dto = EspnTeamDto(id: null, displayName: 'Toulon');

      expect(isEspnTeamInCompetition(dto, validTeamIds), isFalse);
      expect(isEspnTeamInCompetition(null, validTeamIds), isFalse);
    });

    test('Sur les vraies réponses, seul le fantôme du 26/09 est arrêté', () {
      Map<String, dynamic> read(String name) =>
          jsonDecode(File('test/fixtures/espn/$name').readAsStringSync())
              as Map<String, dynamic>;

      final validIds = collectEspnTeamIds(
        EspnStandingsDto.fromJson(read('standings_top14_2027.json')),
      );
      final events = EspnScoreboardDto.fromJson(
        read('scoreboard_top14_2026-09-26.json'),
      ).events!;

      final refused = [
        for (final event in events)
          if (!event.competitions!.single.competitors!.every(
            (c) => isEspnTeamInCompetition(c.team, validIds),
          ))
            event.id,
      ];

      expect(validIds.length, 14);
      expect(refused, ['604853']);
    });
  });

  group('findEspnStat', () {
    const stats = [
      EspnStatDto(name: 'gamesWon', value: 3.0),
      EspnStatDto(name: 'avgPointsFor', value: 20.75),
      EspnStatDto(name: 'overall', value: null),
      EspnStatDto(name: 'points', value: -2.0),
      EspnStatDto(name: 'rank', value: 1.0),
      EspnStatDto(name: 'rank', value: 2.0),
    ];

    test('Lit une stat entière par son nom', () {
      expect(findEspnStat(stats, 'gamesWon'), 3);
    });

    test('Accepte une valeur négative (pénalité)', () {
      expect(findEspnStat(stats, 'points'), -2);
    });

    test('Rend null pour une stat absente', () {
      expect(findEspnStat(stats, 'gamesLost'), isNull);
    });

    test('Rend null sans liste de stats', () {
      expect(findEspnStat(null, 'gamesWon'), isNull);
    });

    test('Rend null pour une stat sans valeur', () {
      expect(findEspnStat(stats, 'overall'), isNull);
    });

    test('Rend null pour une valeur non entière', () {
      expect(findEspnStat(stats, 'avgPointsFor'), isNull);
    });

    test('Rend null pour une stat en double (ambiguë)', () {
      expect(findEspnStat(stats, 'rank'), isNull);
    });

    test('Lit les stats de Toulouse dans la vraie réponse', () {
      final json = jsonDecode(
        File('test/fixtures/espn/standings_top14_2027.json').readAsStringSync(),
      );
      final standings = EspnStandingsDto.fromJson(json as Map<String, dynamic>);
      final toulouse = standings.children!.single.standings!.entries!.first;

      expect(toulouse.team!.id, '25922');
      expect(findEspnStat(toulouse.stats, 'rank'), 1);
      expect(findEspnStat(toulouse.stats, 'gamesWon'), 3);
      expect(findEspnStat(toulouse.stats, 'gamesLost'), 1);
      expect(findEspnStat(toulouse.stats, 'bonusPointsTry'), 2);
      expect(findEspnStat(toulouse.stats, 'points'), 15);
    });
  });

  group('EspnMatchMapper sur les vraies réponses', () {
    Map<String, dynamic> read(String name) =>
        jsonDecode(File('test/fixtures/espn/$name').readAsStringSync())
            as Map<String, dynamic>;

    const top14 = Competition(
      id: '270559',
      name: 'Top 14',
      shortName: 'TOP14',
      format: CompetitionFormat.league,
    );

    // Le mapper tel que le repository le construira : classement d'abord.
    final mapper = EspnMatchMapper(
      competition: top14,
      teamNames: const {
        '143737': (name: 'Union Bordeaux-Bègles', shortName: 'UBB'),
      },
      validTeamIds: collectEspnTeamIds(
        EspnStandingsDto.fromJson(read('standings_top14_2027.json')),
      ),
    );

    test('Le 20/09 : UBB 40-10 Stade Français, match terminé', () {
      final result = mapper.mapScoreboard(
        EspnScoreboardDto.fromJson(read('scoreboard_top14_2026-09-20.json')),
      );

      expect(result.rejections, isEmpty);
      expect(result.matches, [
        Match(
          id: '604380',
          competition: top14,
          kickoffUtc: DateTime.utc(2026, 9, 20, 19, 5),
          status: MatchStatus.finished,
          // Dans la table : noms français.
          homeTeam: const Team(
            id: '143737',
            name: 'Union Bordeaux-Bègles',
            shortName: 'UBB',
          ),
          // Hors de la table : repli sur le `displayName` d'ESPN.
          awayTeam: const Team(
            id: '25921',
            name: 'Stade Francais Paris',
            shortName: 'STA',
          ),
          homeScore: 40,
          awayScore: 10,
        ),
      ]);
    });

    test('Le 26/09 : le fantôme est écarté, les 6 vrais matchs passent', () {
      final result = mapper.mapScoreboard(
        EspnScoreboardDto.fromJson(read('scoreboard_top14_2026-09-26.json')),
      );

      expect(result.rejections.length, 1);
      expect(result.rejections.single.id, '604853');
      expect(result.rejections.single.reason, contains('fantôme'));

      expect(result.matches.length, 6);

      final toulon = result.matches.singleWhere((m) => m.id == '604385');
      expect(toulon.status, MatchStatus.planned);
      expect(toulon.homeScore, isNull);
      expect(toulon.awayScore, isNull);
    });

    test('Sans ensemble d’ids valides, aucun match n’est filtré', () {
      const unfiltered = EspnMatchMapper(
        competition: top14,
        teamNames: {},
        validTeamIds: null,
      );

      final result = unfiltered.mapScoreboard(
        EspnScoreboardDto.fromJson(read('scoreboard_top14_2026-09-26.json')),
      );

      expect(result.rejections, isEmpty);
      expect(result.matches.length, 7);
    });

    // Toulon - Vannes du 26/09, relevé pendant le match (heure de Paris).
    const snapshots = [
      (
        time: '16-40',
        status: MatchStatus.inProgress,
        phase: MatchPhase.firstHalf,
        home: 0,
        away: 0,
      ),
      (
        time: '17-30',
        status: MatchStatus.inProgress,
        phase: MatchPhase.halftime,
        home: 7,
        away: 10,
      ),
      (
        time: '17-45',
        status: MatchStatus.inProgress,
        phase: MatchPhase.secondHalf,
        home: 7,
        away: 10,
      ),
      (
        time: '18-30',
        status: MatchStatus.finished,
        phase: null,
        home: 28,
        away: 10,
      ),
    ];

    for (final snapshot in snapshots) {
      test('Toulon - Vannes à ${snapshot.time} : ${snapshot.status.name} '
          '${snapshot.home}-${snapshot.away}', () {
        final result = mapper.mapScoreboard(
          EspnScoreboardDto.fromJson(
            read('scoreboard_top14_2026-09-26_${snapshot.time}.json'),
          ),
        );

        expect(result.rejections, isEmpty);
        final match = result.matches.single;
        expect(match.status, snapshot.status);
        expect(match.homeScore, snapshot.home);
        expect(match.awayScore, snapshot.away);
        expect(match.phase, snapshot.phase);
      });
    }
  });

  // Un match valide, puis une seule chose abîmée par test : chaque règle de
  // _mapEvent doit rejeter, et dire pourquoi (le motif ira dans les logs).
  group('EspnMatchMapper : un rejet par règle', () {
    const toulon = EspnTeamDto(id: '25986', displayName: 'Toulon');
    const vannes = EspnTeamDto(id: '25977', displayName: 'Vannes');
    const unnamed = EspnTeamDto(id: '999', displayName: null);
    const english = EspnTeamDto(id: '111', displayName: 'Bath');
    const finished = EspnTypeDto(
      name: 'STATUS_FINAL',
      state: 'post',
      completed: true,
    );

    const mapper = EspnMatchMapper(
      competition: Competition(
        id: '270559',
        name: 'Top 14',
        shortName: 'TOP14',
        format: CompetitionFormat.league,
      ),
      teamNames: espnTeamNames,
      // '999' est au classement mais sans nom connu ; Bath n'y est pas.
      validTeamIds: {'25986', '25977', '999'},
    );

    EspnEventDto eventOf({
      String? id = '604385',
      String? date = '2026-09-26T14:30Z',
      EspnTypeDto? type = finished,
      EspnTeamDto? home = toulon,
      EspnTeamDto? away = vannes,
      String? homeScore = '28',
      String? awayScore = '10',
      bool withHome = true,
      bool withAway = true,
    }) => EspnEventDto(
      id: id,
      date: date,
      status: EspnStatusDto(type: type),
      competitions: [
        EspnCompetitionDto(
          competitors: [
            if (withHome)
              EspnCompetitorDto(
                homeAway: espnHome,
                score: homeScore,
                team: home,
              ),
            if (withAway)
              EspnCompetitorDto(
                homeAway: espnAway,
                score: awayScore,
                team: away,
              ),
          ],
        ),
      ],
    );

    /// Le motif du rejet unique de [event].
    String reasonOf(EspnEventDto event) {
      final result = mapper.mapScoreboard(EspnScoreboardDto(events: [event]));
      expect(result.matches, isEmpty);
      return result.rejections.single.reason;
    }

    test('Le match de référence passe', () {
      final result = mapper.mapScoreboard(
        EspnScoreboardDto(events: [eventOf()]),
      );

      expect(result.rejections, isEmpty);
      expect(result.matches.single.homeScore, 28);
    });

    final cases = <(String, EspnEventDto Function(), String)>[
      ('sans id', () => eventOf(id: null), 'identifiant'),
      ('sans camp domicile', () => eventOf(withHome: false), 'domicile'),
      ('sans camp extérieur', () => eventOf(withAway: false), 'extérieur'),
      // Les deux sens : distingue `||` de `&&` dans le filtre.
      ('fantôme à domicile seulement', () => eventOf(home: english), 'fantôme'),
      (
        'fantôme à l’extérieur seulement',
        () => eventOf(away: english),
        'fantôme',
      ),
      ('domicile sans nom', () => eventOf(home: unnamed), 'domicile'),
      ('extérieur sans nom', () => eventOf(away: unnamed), 'extérieur'),
      ('statut inconnu', () => eventOf(type: null), 'statut'),
      ('date illisible', () => eventOf(date: 'demain'), 'date'),
      ('score domicile absent', () => eventOf(homeScore: null), 'domicile'),
      ('score extérieur absent', () => eventOf(awayScore: null), 'extérieur'),
    ];

    for (final (label, build, keyword) in cases) {
      test('Rejette un match $label, en disant pourquoi', () {
        expect(reasonOf(build()), contains(keyword));
      });
    }
  });

  group('EspnStandingsMapper', () {
    const mapper = EspnStandingsMapper(teamNames: espnTeamNames, season: 2027);

    /// Les 9 stats obligatoires d'une ligne, sauf celles de [without].
    List<EspnStatDto> statsOf({Set<String> without = const {}}) => [
      for (final (name, value) in const [
        ('rank', 12.0),
        ('gamesWon', 2.0),
        ('gamesDrawn', 0.0),
        ('gamesLost', 2.0),
        ('pointsFor', 90.0),
        ('pointsAgainst', 101.0),
        ('bonusPointsTry', 1.0),
        ('bonusPointsLosing', 1.0),
        ('points', 10.0),
      ])
        if (!without.contains(name)) EspnStatDto(name: name, value: value),
    ];

    EspnStandingsDto standingsOf(List<EspnStandingEntryDto> entries) =>
        EspnStandingsDto(
          children: [
            EspnStandingsGroupDto(
              standings: EspnStandingsTableDto(entries: entries),
            ),
          ],
        );

    const toulon = EspnTeamDto(id: '25986', displayName: 'Toulon');

    test('Traduit une ligne complète', () {
      final result = mapper.mapStandings(
        standingsOf([EspnStandingEntryDto(team: toulon, stats: statsOf())]),
      );

      expect(result.rejections, isEmpty);
      final row = result.rows.single;
      expect(row.team.name, 'RC Toulon');
      expect(row.team.shortName, 'RCT');
      expect(row.season, 2027);
      expect(row.rank, 12);
      expect(row.won, 2);
      expect(row.drawn, 0);
      expect(row.lost, 2);
      expect(row.pointsFor, 90);
      expect(row.pointsAgainst, 101);
      expect(row.tryBonus, 1);
      expect(row.losingBonus, 1);
      expect(row.points, 10);
    });

    test('Lit les essais marqués et encaissés quand ESPN les donne', () {
      final result = mapper.mapStandings(
        standingsOf([
          EspnStandingEntryDto(
            team: toulon,
            stats: [
              ...statsOf(),
              const EspnStatDto(name: 'triesFor', value: 34),
              const EspnStatDto(name: 'triesAgainst', value: 26),
            ],
          ),
        ]),
      );

      final row = result.rows.single;
      expect(row.triesFor, 34);
      expect(row.triesAgainst, 26);
    });

    test('Sans essais chez ESPN : la ligne passe, essais inconnus', () {
      final result = mapper.mapStandings(
        standingsOf([EspnStandingEntryDto(team: toulon, stats: statsOf())]),
      );

      expect(result.rejections, isEmpty);
      expect(result.rows.single.triesFor, isNull);
      expect(result.rows.single.triesAgainst, isNull);
    });

    test('Un classement à un seul groupe n’a pas de poule', () {
      // ESPN nomme aussi le groupe unique (« Top 14 ») : ce n'est pas une
      // poule.
      final result = mapper.mapStandings(
        EspnStandingsDto(
          children: [
            EspnStandingsGroupDto(
              name: 'Top 14',
              standings: EspnStandingsTableDto(
                entries: [EspnStandingEntryDto(team: toulon, stats: statsOf())],
              ),
            ),
          ],
        ),
      );

      expect(result.rows.single.group, isNull);
    });

    test('Dès deux groupes, chaque ligne a sa poule', () {
      EspnStandingsGroupDto pool(String name) => EspnStandingsGroupDto(
        name: name,
        standings: EspnStandingsTableDto(
          entries: [EspnStandingEntryDto(team: toulon, stats: statsOf())],
        ),
      );

      final result = mapper.mapStandings(
        EspnStandingsDto(children: [pool('Pool A'), pool('Pool B')]),
      );

      expect(result.rows.map((r) => r.group), ['Poule A', 'Poule B']);
    });

    test('Plusieurs groupes : chaque ligne porte sa poule, en français', () {
      final result = mapper.mapStandings(
        EspnStandingsDto.fromJson(
          jsonDecode(
            File('test/fixtures/espn/standings_champions_cup_2027.json')
                .readAsStringSync(),
          ) as Map<String, dynamic>,
        ),
      );

      expect(result.rejections, isEmpty);
      expect(result.rows, hasLength(24));
      expect(result.rows.map((r) => r.group).toSet(), {
        'Poule 1',
        'Poule 2',
        'Poule 3',
        'Poule 4',
      });
      final pau = result.rows.singleWhere((r) => r.team.id == '270567');
      expect(pau.group, 'Poule 1');
      expect(pau.rank, 2);
    });

    test('Rejette une ligne sans équipe, garde les autres', () {
      final result = mapper.mapStandings(
        standingsOf([
          EspnStandingEntryDto(team: null, stats: statsOf()),
          EspnStandingEntryDto(team: toulon, stats: statsOf()),
        ]),
      );

      expect(result.rows.single.team.id, '25986');
      expect(result.rejections.single.id, isNull);
      expect(result.rejections.single.reason, contains('équipe'));
    });

    test('Rejette une ligne à qui il manque une stat, en la nommant', () {
      final result = mapper.mapStandings(
        standingsOf([
          EspnStandingEntryDto(
            team: toulon,
            stats: statsOf(without: {'gamesWon'}),
          ),
        ]),
      );

      expect(result.rows, isEmpty);
      final rejection = result.rejections.single;
      expect(rejection.id, '25986');
      expect(rejection.reason, contains('gamesWon'));
    });

    test('Rejette une ligne sans stats du tout', () {
      final result = mapper.mapStandings(
        standingsOf([const EspnStandingEntryDto(team: toulon, stats: null)]),
      );

      expect(result.rows, isEmpty);
      expect(result.rejections, hasLength(1));
    });

    test('Rend un résultat vide sans classement', () {
      final result = mapper.mapStandings(null);

      expect(result.rows, isEmpty);
      expect(result.rejections, isEmpty);
    });

    test('Traduit les 14 lignes de la vraie réponse', () {
      final json = jsonDecode(
        File('test/fixtures/espn/standings_top14_2027.json').readAsStringSync(),
      );
      final result = mapper.mapStandings(
        EspnStandingsDto.fromJson(json as Map<String, dynamic>),
      );

      expect(result.rejections, isEmpty);
      expect(result.rows, hasLength(14));

      final toulouse = result.rows.first;
      expect(toulouse.team.shortName, 'TLS');
      expect(toulouse.rank, 1);
      expect(toulouse.played, 4);
      expect(toulouse.pointsDifference, 61);
      expect(toulouse.points, 15);
    });
  });
  group('frenchGroupName', () {
    test('traduit les poules et garde le reste', () {
      expect(frenchGroupName('Pool 1'), 'Poule 1');
      expect(frenchGroupName('Pool A'), 'Poule A');
      expect(frenchGroupName('Northern Hemisphere'), 'Northern Hemisphere');
      expect(frenchGroupName(null), isNull);
      expect(frenchGroupName(''), isNull);
    });
  });
}
