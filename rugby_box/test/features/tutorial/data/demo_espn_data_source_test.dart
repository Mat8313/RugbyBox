import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/data/espn/espn_team_names.dart';
import 'package:rugby_box/core/data/rugby_repository.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/time/paris_time.dart';
import 'package:rugby_box/features/live/domain/solo_live_matches.dart';
import 'package:rugby_box/features/match/data/form_mapper.dart';
import 'package:rugby_box/features/match/data/lineup_mapper.dart';
import 'package:rugby_box/features/match/data/timeline_mapper.dart';
import 'package:rugby_box/features/multiplex/domain/multiplex_matches.dart';
import 'package:rugby_box/features/tutorial/data/demo_espn_data_source.dart';

const _toulouse = '25922';

/// Samedi 13 décembre 2026, 16 h 02 à Paris.
final _now = DateTime.utc(2026, 12, 13, 15, 2);

void main() {
  group('cohérence', _coherenceTests);
  group('instantané', _snapshotTests);

  late DemoEspnDataSource demo;
  late RugbyRepository repository;

  setUp(() {
    demo = DemoEspnDataSource(favoriteId: _toulouse, now: () => _now);
    repository = RugbyRepository(
      dataSource: demo,
      competition: top14,
      now: () => _now,
    );
  });

  Future<List<Match>> today() => repository.fetchMatches(parisDay(_now));

  test(
    'la journée : le favori en direct, à domicile, et tout le reste',
    () async {
      final matches = await today();

      final favorite = matches.firstWhere((m) => m.id == demoFavoriteMatchId);
      expect(favorite.homeTeam.id, _toulouse);
      expect(favorite.homeTeam.name, 'Stade Toulousain');
      expect(favorite.status, MatchStatus.inProgress);
      expect((favorite.homeScore, favorite.awayScore), (10, 6));
      expect(
        matches.map((m) => m.status),
        containsAll(MatchStatus.values.take(3)),
      );
      expect(matches, hasLength(6));
    },
  );

  test('juste après minuit, les matchs du jour restent ceux du jour', () async {
    // 0 h 10 à Paris : les coups d'envoi (25 min, 55 min, 3 h plus tôt)
    // tombent la veille.
    final night = DateTime.utc(2026, 12, 13, 23, 10);
    final source = DemoEspnDataSource(favoriteId: _toulouse, now: () => night);
    final atNight = RugbyRepository(
      dataSource: source,
      competition: top14,
      now: () => night,
    );

    final matches = await atNight.fetchMatches(parisDay(night));
    final yesterday = await atNight.fetchMatches(
      parisDay(night).subtract(const Duration(days: 1)),
    );

    expect(matches, hasLength(6));
    expect(matches.map((m) => m.id), contains(demoFavoriteMatchId));
    expect(yesterday, isEmpty);
  });

  test('la journée suivante à une heure de match', () async {
    final next = await repository.fetchMatches(
      parisDay(_now).add(const Duration(days: 7)),
    );

    expect(next, hasLength(7));
    expect(next.map((m) => parisTime(m.kickoffUtc).hour).toSet(), {14, 16});
  });

  test('de quoi remplir le Multiplex et la page Direct', () async {
    final matches = await today();

    final multiplex = multiplexMatches(matches, _toulouse);
    expect(multiplex.map((m) => m.id), [demoFavoriteMatchId, 'demo-multiplex']);
    expect(soloLiveMatches(matches, _toulouse, multiplex).map((m) => m.id), [
      'demo-direct',
    ]);
  });

  test('la semaine suivante : les 14 clubs jouent, une fois chacun', () async {
    final next = await repository.fetchMatches(
      parisDay(_now.add(const Duration(days: 7))),
    );

    final teams = [
      for (final m in next) ...[m.homeTeam.id, m.awayTeam.id],
    ];
    expect(teams.toSet(), espnTeamNames.keys.toSet());
    expect(teams, hasLength(14));
  });

  test('un jour sans démo : rien', () async {
    expect(
      await repository.fetchMatches(
        parisDay(_now.add(const Duration(days: 2))),
      ),
      isEmpty,
    );
  });

  test(
    'le classement : 14 clubs, le favori troisième, rangs dans l’ordre',
    () async {
      final rows = await repository.fetchStandings(parisDay(_now));

      expect(rows, hasLength(14));
      expect(rows[2].team.id, _toulouse);
      expect([for (final r in rows) r.rank], [for (var i = 1; i <= 14; i++) i]);
      for (final row in rows) {
        expect(row.won + row.drawn + row.lost, 11, reason: row.team.name);
      }
      // Jamais un club devant un autre qui a plus de points.
      for (var i = 1; i < rows.length; i++) {
        expect(
          rows[i].points,
          lessThanOrEqualTo(rows[i - 1].points),
          reason: rows[i].team.name,
        );
      }
    },
  );

  test('les autres compétitions sont vides', () async {
    final cup = competitionById('271937')!;
    final other = RugbyRepository(
      dataSource: demo,
      competition: cup,
      now: () => _now,
    );

    expect(await other.fetchMatches(parisDay(_now)), isEmpty);
  });

  test(
    'la feuille de match : compos, fil cohérent avec le score, forme',
    () async {
      final summary = await demo.fetchSummary('270559', demoFavoriteMatchId);

      final lineup = mapEspnLineup(summary)!;
      expect(lineup.home.starters, hasLength(15));
      expect(lineup.away.replacements, hasLength(8));

      final timeline = mapEspnTimeline(summary);
      expect(timeline, hasLength(5));
      expect((timeline.last.homeScore, timeline.last.awayScore), (10, 6));

      final form = mapEspnForm(summary);
      expect(form.home, hasLength(5));
      expect(form.away, hasLength(5));
      expect(form.headToHead, hasLength(3));
    },
  );

  test('un essai du favori : score et fil suivent', () async {
    demo.scoreTry();

    final favorite = (await today()).firstWhere(
      (m) => m.id == demoFavoriteMatchId,
    );
    expect((favorite.homeScore, favorite.awayScore), (17, 6));
    final timeline = mapEspnTimeline(
      await demo.fetchSummary('270559', demoFavoriteMatchId),
    );
    expect(timeline, hasLength(7));
    expect(timeline.last.clock, "27'");
    expect((timeline.last.homeScore, timeline.last.awayScore), (17, 6));
  });

  test('match inconnu : un résumé vide', () async {
    final summary = await demo.fetchSummary('270559', 'inconnu');

    expect(mapEspnLineup(summary), isNull);
    expect(mapEspnTimeline(summary), isEmpty);
  });
}

/// Cohérence de la démo, au-delà de ce que la visite regarde : chaque
/// chiffre affiché doit pouvoir se recalculer à partir des autres.
void _coherenceTests() {
  late DemoEspnDataSource demo;
  late RugbyRepository repository;

  setUp(() {
    demo = DemoEspnDataSource(favoriteId: _toulouse, now: () => _now);
    repository = RugbyRepository(
      dataSource: demo,
      competition: top14,
      now: () => _now,
    );
  });

  test('la phase suit la dernière minute jouée', () async {
    final matches = await repository.fetchMatches(parisDay(_now));
    MatchPhase? phaseOf(String id) =>
        matches.firstWhere((m) => m.id == id).phase;

    // Dernier événement à la 22e : première période ; à la 51e : seconde.
    expect(phaseOf(demoFavoriteMatchId), MatchPhase.firstHalf);
    expect(phaseOf('demo-direct'), MatchPhase.secondHalf);
  });

  test('le score du fil monte événement après événement', () async {
    final timeline = mapEspnTimeline(
      await demo.fetchSummary('270559', 'demo-direct'),
    );

    expect(
      [for (final e in timeline) (e.homeScore, e.awayScore)],
      [
        (5, 0), // essai
        (7, 0), // transformation
        (7, 5), // essai adverse
        (7, 5), // carton jaune : rien ne bouge
        (10, 5), // pénalité
        (10, 10),
        (10, 12),
        (15, 12),
      ],
    );
    expect(
      [for (final e in timeline) e.home],
      [true, true, false, true, true, false, false, true],
    );
  });

  test('les buteurs du fil sont sur la feuille de match', () async {
    final summary = await demo.fetchSummary('270559', 'demo-direct');
    final lineup = mapEspnLineup(summary)!;
    final names = {
      for (final p in [
        ...lineup.home.starters,
        ...lineup.home.replacements,
        ...lineup.away.starters,
        ...lineup.away.replacements,
      ])
        p.name,
    };

    for (final event in mapEspnTimeline(summary)) {
      expect(names, contains(event.player), reason: event.clock);
    }
  });

  test('23 joueurs différents par club, et pas les mêmes en face', () async {
    final lineup = mapEspnLineup(
      await demo.fetchSummary('270559', demoFavoriteMatchId),
    )!;
    final home = [...lineup.home.starters, ...lineup.home.replacements];
    final away = [...lineup.away.starters, ...lineup.away.replacements];

    expect(home.map((p) => p.number), [for (var n = 1; n <= 23; n++) n]);
    expect(home.map((p) => p.name).toSet(), hasLength(23));
    expect(
      home
          .map((p) => p.name)
          .toSet()
          .intersection(away.map((p) => p.name).toSet()),
      isEmpty,
    );
  });

  test(
    'le classement : premier, dernier et un nul, chiffre par chiffre',
    () async {
      final rows = await repository.fetchStandings(parisDay(_now));
      List<int> line(int index) {
        final r = rows[index];
        return [
          r.won,
          r.drawn,
          r.lost,
          r.pointsFor,
          r.pointsAgainst,
          r.triesFor!,
          r.triesAgainst!,
          r.tryBonus,
          r.losingBonus,
          r.points,
        ];
      }

      expect(line(0), [10, 0, 1, 300, 180, 37, 22, 3, 1, 44]);
      expect(line(5), [7, 1, 3, 255, 220, 31, 27, 2, 1, 33]);
      expect(line(13), [1, 1, 9, 183, 284, 22, 35, 0, 3, 9]);
    },
  );

  test('la forme : 5 matchs, une semaine d’écart, 3 victoires', () async {
    final form = mapEspnForm(
      await demo.fetchSummary('270559', demoFavoriteMatchId),
    );
    final kickoff = (await repository.fetchMatches(parisDay(_now)))
        .firstWhere((m) => m.id == demoFavoriteMatchId)
        .kickoffUtc;

    for (final games in [form.home, form.away]) {
      expect(
        [for (final g in games) g.score > g.opponentScore],
        [true, false, true, true, false],
      );
      expect(
        [for (final g in games) g.atHome],
        [true, false, true, false, true],
      );
      expect(
        [for (final g in games) kickoff.difference(g.kickoffUtc).inDays],
        [7, 14, 21, 28, 35],
      );
      expect(
        [for (final g in games) (g.score, g.opponentScore)],
        [(26, 17), (15, 22), (24, 19), (23, 20), (15, 22)],
      );
    }
  });

  test('le face-à-face : 3 saisons, domicile en alternance', () async {
    final form = mapEspnForm(
      await demo.fetchSummary('270559', demoFavoriteMatchId),
    );

    expect([for (final g in form.headToHead) g.atHome], [false, true, false]);
    expect(
      [for (final g in form.headToHead) (g.score, g.opponentScore)],
      [(18, 21), (24, 13), (18, 27)],
    );
  });
}

/// Le fichier de référence de [_snapshotTests].
final _snapshotFile = File('test/features/tutorial/data/demo_snapshot.txt');

/// Tout ce que l'app voit de la démo, passé par les vrais mappers, comparé
/// à un fichier de référence : un match, un score, un nom ou une heure qui
/// bouge par erreur fait échouer le test. Une donnée que l'app ne lit pas
/// n'y est pas, et peut changer librement.
///
/// Après un changement voulu de la démo, régénérer le fichier puis relire
/// son diff :
///   DEMO_SNAPSHOT=update flutter test test/features/tutorial/data/demo_espn_data_source_test.dart
void _snapshotTests() {
  Future<String> snapshot() async {
    final demo = DemoEspnDataSource(favoriteId: _toulouse, now: () => _now);
    final repository = RugbyRepository(
      dataSource: demo,
      competition: top14,
      now: () => _now,
    );
    final out = StringBuffer();
    Future<void> summaryOf(String id) async {
      final summary = await demo.fetchSummary('270559', id);
      out
        ..writeln('  fil : ${mapEspnTimeline(summary)}')
        ..writeln('  compositions : ${mapEspnLineup(summary)}')
        ..writeln('  forme : ${mapEspnForm(summary)}');
    }

    Future<void> day(String title, DateTime day) async {
      out.writeln('== $title');
      for (final match in await repository.fetchMatches(day)) {
        out.writeln(match);
        await summaryOf(match.id);
      }
    }

    final today = parisDay(_now);
    await day('aujourd\'hui', today);
    await day('journée suivante', today.add(const Duration(days: 7)));
    out.writeln('== classement');
    (await repository.fetchStandings(today)).forEach(out.writeln);
    demo.scoreTry();
    await day('après l\'essai', today);
    return out.toString();
  }

  test('rend exactement les données de référence', () async {
    final actual = await snapshot();
    if (Platform.environment['DEMO_SNAPSHOT'] == 'update') {
      _snapshotFile.writeAsStringSync(actual);
    }
    expect(actual, _snapshotFile.readAsStringSync());
  });

  test('arrondit l\'heure aux 5 minutes du dessous', () async {
    // 16 h 08 : 16 h 05 (et pas 16 h 06 ni 16 h 08), coup d'envoi du
    // favori 25 min plus tôt.
    final at = DateTime.utc(2026, 12, 13, 15, 8);
    final demo = DemoEspnDataSource(favoriteId: _toulouse, now: () => at);
    final matches = await RugbyRepository(
      dataSource: demo,
      competition: top14,
      now: () => at,
    ).fetchMatches(parisDay(at));

    final favorite = matches.firstWhere((m) => m.id == demoFavoriteMatchId);
    expect(favorite.kickoffUtc, DateTime.utc(2026, 12, 13, 14, 40));
  });

  test('ne répond que pour le Top 14', () async {
    final demo = DemoEspnDataSource(favoriteId: _toulouse, now: () => _now);

    expect((await demo.fetchStandings('271937', 2027)).children, isEmpty);
    expect(
      (await demo.fetchScoreboard('271937', parisDay(_now))).events,
      isEmpty,
    );
  });
}
