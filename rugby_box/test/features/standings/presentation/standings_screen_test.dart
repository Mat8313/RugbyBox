import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/data/espn/espn_data_source.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';
import 'package:rugby_box/core/time/clock_sync.dart';
import 'package:rugby_box/features/settings/domain/settings.dart';
import 'package:rugby_box/features/settings/presentation/settings_notifier.dart';
import 'package:rugby_box/features/standings/domain/live_standings.dart';
import 'package:rugby_box/features/standings/presentation/live_standings_provider.dart';
import 'package:rugby_box/features/standings/presentation/standings_screen.dart';

import '../../../support/fixture_data_source.dart';
import '../../../support/memory_data_source.dart';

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
    expect(find.text('Poule 2 · Saison 2026-27'), findsOneWidget);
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
}
