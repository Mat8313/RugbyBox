import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/app/home_carousel.dart';
import 'package:rugby_box/app/rugby_box_app.dart';
import 'package:rugby_box/core/config/app_config.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/domain/competition.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/core/ui/box_palette.dart';
import 'package:rugby_box/core/ui/vision_page.dart';
import 'package:rugby_box/features/favorite/presentation/favorite_page.dart';
import 'package:rugby_box/features/fixtures/presentation/matches_screen.dart';
import 'package:rugby_box/features/live/presentation/live_page.dart';
import 'package:rugby_box/features/multiplex/presentation/multiplex_page.dart'
    show multiplexProvider;
import 'package:rugby_box/features/standings/presentation/standings_notifier.dart';
import 'package:rugby_box/features/standings/presentation/standings_screen.dart';

import 'support/fixture_data_source.dart';
import 'support/memory_data_source.dart';

/// Une journée complète (20/09) et le classement 2027, lus hors du temps
/// simulé des tests widget.
Future<MemoryDataSource> _realData(WidgetTester tester) async {
  const files = FixtureDataSource(
    scoreboardFile: 'scoreboard_top14_2026-09-20.json',
    standingsFile: 'standings_top14_2027.json',
  );
  return (await tester.runAsync(
    () async => MemoryDataSource(
      await files.fetchScoreboard(fixtureLeague, DateTime(0)),
      await files.fetchStandings(fixtureLeague, 0),
    ),
  ))!;
}

void main() {
  testWidgets("L'app démarre sur la page du favori", (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appConfigProvider.overrideWithValue(
            const AppConfig(useMockData: true),
          ),
          espnDataSourceProvider.overrideWithValue(const StuckDataSource()),
        ],
        child: const RugbyBoxApp(),
      ),
    );

    expect(find.byType(HomeCarousel), findsOneWidget);
    expect(find.byType(FavoritePage), findsOneWidget);
    expect(find.text('Données fictives'), findsOneWidget);
  });

  group('Page Multiplex dans le carrousel', () {
    Future<List<Widget>> pagesWith(
      WidgetTester tester,
      List<Match> multiplex,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWithValue(
              const AppConfig(useMockData: false),
            ),
            espnDataSourceProvider.overrideWithValue(const StuckDataSource()),
            multiplexProvider.overrideWithValue(multiplex),
            livePagesProvider.overrideWithValue((
              multiplex: multiplex.isNotEmpty,
              live: false,
            )),
          ],
          child: const RugbyBoxApp(),
        ),
      );
      return tester.widget<HomeCarousel>(find.byType(HomeCarousel)).pages;
    }

    testWidgets('absente hors d’un créneau en direct', (tester) async {
      expect(await pagesWith(tester, []), hasLength(3));
    });

    testWidgets('deuxième page pendant un créneau en direct', (tester) async {
      final live = Match(
        id: '1',
        competition: top14,
        kickoffUtc: DateTime.utc(2026, 12, 12, 15, 35),
        status: MatchStatus.inProgress,
        homeTeam: const Team(id: '1', name: 'A', shortName: 'A'),
        awayTeam: const Team(id: '2', name: 'B', shortName: 'B'),
      );

      final pages = await pagesWith(tester, [live, live.copyWith(id: '2')]);

      expect(pages, hasLength(4));
      expect(pages[1].runtimeType.toString(), contains('Multiplex'));
    });
  });

  testWidgets('une page de classement par compétition retenue', (tester) async {
    final champions = competitionById('271937')!;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appConfigProvider.overrideWithValue(
            const AppConfig(useMockData: false),
          ),
          espnDataSourceProvider.overrideWithValue(const StuckDataSource()),
          standingsCompetitionsProvider.overrideWithValue([top14, champions]),
        ],
        child: const RugbyBoxApp(),
      ),
    );

    final pages = tester.widget<HomeCarousel>(find.byType(HomeCarousel)).pages;

    expect(pages, hasLength(4));
    expect(
      [
        for (final page in pages.skip(2))
          (page as dynamic).competition as Competition,
      ],
      [top14, champions],
    );
  });

  // Touch Display 2 (1280×720) en `devicePixelRatio` 1,5, dans les deux sens,
  // de jour et de nuit. Un débordement ferait échouer le test.
  for (final (name, size) in [
    ('paysage', const Size(853, 480)),
    ('portrait', const Size(480, 853)),
  ]) {
    for (final (theme, palette) in [
      ('jour', BoxPalette.day),
      ('nuit', BoxPalette.night),
    ]) {
      for (final (page, child) in [
        ('Matchs du jour', const MatchesScreen() as Widget),
        ('Classement', const StandingsScreen()),
      ]) {
        testWidgets('« $page » tient dans l’écran en $name, $theme', (
          tester,
        ) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final source = await _realData(tester);

          await tester.pumpWidget(
            ProviderScope(
              overrides: [espnDataSourceProvider.overrideWithValue(source)],
              child: MaterialApp(
                theme: ThemeData(extensions: [palette]),
                home: Scaffold(
                  body: VisionPage(title: page, child: child),
                ),
              ),
            ),
          );
          await tester.pump();

          expect(tester.takeException(), isNull);
          if (child is StandingsScreen) {
            // Les 14 lignes sont visibles : pas de défilement.
            expect(find.byType(StandingTile).hitTestable(), findsNWidgets(14));
          } else {
            expect(find.byType(MatchTile).hitTestable(), findsWidgets);
          }
        });
      }
    }
  }
}
