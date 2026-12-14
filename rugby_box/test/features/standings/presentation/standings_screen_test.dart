import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/data/espn/espn_data_source.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';
import 'package:rugby_box/core/domain/competition.dart';
import 'package:rugby_box/core/domain/standing_row.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/core/time/clock_sync.dart';
import 'package:rugby_box/core/ui/app_colors.dart';
import 'package:rugby_box/features/settings/domain/settings.dart';
import 'package:rugby_box/features/settings/presentation/settings_notifier.dart';
import 'package:rugby_box/features/standings/domain/live_standings.dart';
import 'package:rugby_box/features/standings/presentation/live_standings_provider.dart';
import 'package:rugby_box/features/standings/presentation/standings_notifier.dart';
import 'package:rugby_box/features/standings/presentation/standings_screen.dart';
import 'package:rugby_box/features/team/presentation/team_page.dart';

import '../../../support/fixture_data_source.dart';
import '../../../support/memory_data_source.dart';

class _FixedStandings extends StandingsNotifier {
  _FixedStandings(super.competition, this._rows);

  final List<StandingRow> _rows;

  @override
  Future<List<StandingRow>> build() async => _rows;
}

StandingRow _ranked(String id, int rank) => StandingRow(
  team: Team(id: id, name: 'Club $id', shortName: id),
  season: 2027,
  rank: rank,
  won: 0,
  drawn: 0,
  lost: 0,
  pointsFor: 0,
  pointsAgainst: 0,
  tryBonus: 0,
  losingBonus: 0,
  points: 0,
);

/// Trois poules de deux ; Toulon (le favori par défaut) dans la Poule 2.
List<StandingRow> _pools() => [
  for (final (i, (id, group)) in [
    ('a1', 'Poule 1'),
    ('a2', 'Poule 1'),
    ('25986', 'Poule 2'),
    ('b2', 'Poule 2'),
    ('c1', 'Poule 3'),
    ('c2', 'Poule 3'),
  ].indexed)
    StandingRow(
      team: Team(id: id, name: 'Club $id', shortName: id),
      group: group,
      season: 2027,
      rank: i % 2 + 1,
      won: 0,
      drawn: 0,
      lost: 0,
      pointsFor: 0,
      pointsAgainst: 0,
      tryBonus: 0,
      losingBonus: 0,
      points: 0,
    ),
];

Future<void> _pumpScreen(
  WidgetTester tester,
  EspnDataSource source, {
  List<LiveStanding>? live,
}) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [
        espnDataSourceProvider.overrideWithValue(source),
        liveStandingsProvider(top14).overrideWithValue(live),
      ],
      child: const MaterialApp(home: Scaffold(body: StandingsScreen())),
    ),
  );
}

/// Le classement 2027 et un jour sans match, lus hors du temps simulé.
Future<MemoryDataSource> _realStandings(WidgetTester tester) async {
  final standings = await tester.runAsync(
    () => const FixtureDataSource(
      scoreboardFile: '',
      standingsFile: 'standings_top14_2027.json',
    ).fetchStandings(fixtureLeague, 0),
  );
  return MemoryDataSource(
    EspnScoreboardDto.fromJson({'events': <Object>[]}),
    standings!,
  );
}

void main() {
  testWidgets('Affiche une roue pendant le chargement', (tester) async {
    await _pumpScreen(tester, const StuckDataSource());

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('Affiche les 14 équipes et la saison', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pumpScreen(tester, await _realStandings(tester));
    await tester.pump();

    expect(find.byType(StandingTile), findsNWidgets(14));
    expect(find.text('Saison 2026-27'), findsOneWidget);
    expect(find.text('RC Toulon'), findsOneWidget);
  });

  testWidgets('Promet un nouvel essai sur une panne prévue', (tester) async {
    await _pumpScreen(tester, StuckDataSource(Exception('réseau coupé')));
    await tester.pump();

    expect(find.textContaining('Nouvel essai'), findsOneWidget);
  });

  testWidgets('Ne promet rien sur un bug', (tester) async {
    await _pumpScreen(tester, StuckDataSource(StateError('bug')));
    await tester.pump();

    expect(find.textContaining('Nouvel essai'), findsNothing);
    expect(find.textContaining('Redémarrez'), findsOneWidget);
  });

  testWidgets('Poules : celle du favori, sur une seule colonne', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final standings = await tester.runAsync(
      () => const FixtureDataSource(
        scoreboardFile: '',
        standingsFile: 'standings_champions_cup_2027.json',
        league: null,
      ).fetchStandings('271937', 2027),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          espnDataSourceProvider.overrideWithValue(
            MemoryDataSource(
              const EspnScoreboardDto(events: []),
              standings!,
              league: null,
            ),
          ),
          // Stade Rochelais, en poule 2.
          initialSettingsProvider.overrideWithValue(
            const Settings(favoriteTeamId: '119318'),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: StandingsScreen(competition: competitionById('271937')!),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(StandingTile), findsNWidgets(6));
    // Le nom de la poule est dans son onglet, la saison dans l'en-tête.
    expect(find.text('Saison 2026-27'), findsOneWidget);
    expect(find.text('Poule 2'), findsOneWidget);
    expect(find.text('Stade Rochelais'), findsOneWidget);
    final lefts = {
      for (final tile in tester.widgetList(find.byType(StandingTile)))
        tester.getTopLeft(find.byWidget(tile)).dx,
    };
    expect(lefts, hasLength(1));
  });

  testWidgets('Une compétition d’une année civile : « Saison 2026 »', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final source = await _realStandings(tester);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          espnDataSourceProvider.overrideWithValue(
            MemoryDataSource(source.scoreboard, source.standings, league: null),
          ),
          clockProvider.overrideWithValue(() => DateTime.utc(2026, 11, 10)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: StandingsScreen(competition: competitionById('17567')!),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Saison 2026'), findsOneWidget);
  });

  group('en direct', () {
    /// Le classement 2027 lu par l'écran, et sa version en direct : les
    /// deux premiers échangés, le 2e (qui joue) passe en tête.
    Future<void> pumpLive(WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final source = await _realStandings(tester);
      await _pumpScreen(tester, source);
      await tester.pump();
      final rows = tester
          .widgetList<StandingTile>(find.byType(StandingTile))
          .map((t) => t.row)
          .toList();
      final live = [
        LiveStanding(
          row: rows[1].copyWith(rank: 1, points: rows[0].points + 1),
          previousRank: 2,
          playing: true,
        ),
        LiveStanding(
          row: rows[0].copyWith(rank: 2),
          previousRank: 1,
          playing: false,
        ),
        for (final row in rows.skip(2))
          LiveStanding(row: row, previousRank: row.rank, playing: false),
      ];
      await _pumpScreen(tester, source, live: live);
      await tester.pump();
    }

    testWidgets('le classement provisoire remplace l’officiel', (tester) async {
      await pumpLive(tester);

      expect(find.text('Provisoire · en direct'), findsOneWidget);
      expect(find.text('Saison 2026-27'), findsNothing);
      final first = tester.widget<StandingTile>(
        find.byType(StandingTile).first,
      );
      expect(first.row.rank, 1);
      expect(first.live?.previousRank, 2);
    });

    testWidgets('une flèche pour les places gagnées ou perdues', (
      tester,
    ) async {
      await pumpLive(tester);

      expect(find.byKey(const ValueKey('rank-up')), findsOneWidget);
      expect(find.byKey(const ValueKey('rank-down')), findsOneWidget);
    });

    testWidgets('un point rouge pour l’équipe qui joue', (tester) async {
      await pumpLive(tester);

      expect(find.byKey(const ValueKey('playing')), findsOneWidget);
    });

    testWidgets('sans match en cours : le classement officiel', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await _pumpScreen(tester, await _realStandings(tester));
      await tester.pump();

      expect(find.text('Provisoire · en direct'), findsNothing);
      expect(find.byKey(const ValueKey('rank-up')), findsNothing);
      expect(find.byKey(const ValueKey('playing')), findsNothing);
    });
  });

  group('barres de zone', () {
    Future<void> pumpTable(
      WidgetTester tester,
      Competition competition,
      List<StandingRow> rows,
    ) async {
      tester.view.physicalSize = const Size(853, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            standingsProvider(competition)
                .overrideWith(() => _FixedStandings(competition, rows)),
            liveStandingsProvider(competition).overrideWithValue(null),
          ],
          child: MaterialApp(
            home: Scaffold(body: StandingsScreen(competition: competition)),
          ),
        ),
      );
      await tester.pump();
    }

    Color? zoneOf(WidgetTester tester, String teamId) {
      final bar = tester.widget<Container>(
        find.byKey(ValueKey('zone-$teamId')),
      );
      return (bar.decoration! as BoxDecoration).color;
    }

    testWidgets('au Top 14 : demi-finale, barrage, relégation', (tester) async {
      await pumpTable(tester, top14, [
        for (var rank = 1; rank <= 14; rank++) _ranked('t$rank', rank),
      ]);

      expect(zoneOf(tester, 't1'), AppColors.zoneSemiFinal);
      expect(zoneOf(tester, 't3'), AppColors.zonePlayoff);
      expect(zoneOf(tester, 't8'), isNull);
      expect(zoneOf(tester, 't13'), AppColors.zoneRelegationPlayoff);
      expect(zoneOf(tester, 't14'), AppColors.zoneRelegation);
    });

    testWidgets('un appui sur une ligne ouvre la fiche du club', (
      tester,
    ) async {
      final cup = competitionById('271937')!;
      await pumpTable(tester, cup, _pools());

      await tester.tap(find.byKey(const ValueKey('zone-25986')));
      await tester.pumpAndSettle();

      final page = tester.widget<TeamPage>(find.byType(TeamPage));
      expect(page.team.id, '25986');
      expect(page.competition, cup);
    });

    testWidgets('pas de zone dans une poule de coupe d’Europe', (tester) async {
      await pumpTable(tester, competitionById('271937')!, _pools());

      expect(zoneOf(tester, '25986'), isNull);
      expect(zoneOf(tester, 'b2'), isNull);
    });
  });

  group('poules', () {
    const interval = Duration(seconds: 12);
    final cup = competitionById('271937')!;

    Future<void> pumpPools(WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            standingsProvider(cup)
                .overrideWith(() => _FixedStandings(cup, _pools())),
            liveStandingsProvider(cup).overrideWithValue(null),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: StandingsScreen(competition: cup, poolInterval: interval),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('la poule du favori d’abord', (tester) async {
      await pumpPools(tester);

      expect(find.text('Club 25986'), findsOneWidget);
      expect(find.text('Club a1'), findsNothing);
      expect(find.textContaining('Poule 2'), findsOneWidget);
    });

    testWidgets('puis les suivantes, une par intervalle, et on recommence', (
      tester,
    ) async {
      await pumpPools(tester);

      await tester.pump(interval);
      await tester.pumpAndSettle();
      expect(find.text('Club c1'), findsOneWidget);
      expect(find.text('Club 25986'), findsNothing);

      await tester.pump(interval);
      await tester.pumpAndSettle();
      expect(find.text('Club a1'), findsOneWidget);

      await tester.pump(interval);
      await tester.pumpAndSettle();
      expect(find.text('Club 25986'), findsOneWidget);
    });

    testWidgets('un onglet par poule, dans l’ordre', (tester) async {
      await pumpPools(tester);

      expect(find.byKey(const ValueKey('rotating-tabs')), findsOneWidget);
      final tabs = [
        for (final name in ['Poule 1', 'Poule 2', 'Poule 3'])
          tester.getTopLeft(find.text(name)).dx,
      ];
      expect(tabs, orderedEquals([...tabs]..sort()));
    });

    testWidgets('un appui sur un onglet montre sa poule tout de suite', (
      tester,
    ) async {
      await pumpPools(tester);

      await tester.tap(find.text('Poule 3'));
      await tester.pumpAndSettle();

      expect(find.text('Club c1'), findsOneWidget);
      expect(find.text('Club 25986'), findsNothing);
    });

    testWidgets('un classement unique ne tourne pas', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pumpScreen(tester, await _realStandings(tester));
      await tester.pump();

      expect(find.byKey(const ValueKey('rotating-tabs')), findsNothing);
    });
  });
}
