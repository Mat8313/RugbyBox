import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/data/espn/espn_data_source.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';
import 'package:rugby_box/core/domain/competition.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/core/time/clock_sync.dart';
import 'package:rugby_box/features/fixtures/presentation/matches_notifier.dart';
import 'package:rugby_box/features/fixtures/presentation/matches_screen.dart';
import 'package:rugby_box/features/fixtures/presentation/upcoming_matches_notifier.dart';
import 'package:rugby_box/features/match/presentation/match_page.dart';

import '../../../support/fixture_data_source.dart';
import '../../../support/memory_data_source.dart';

/// Une feuille de match jamais publiée.
class _NoSummary implements EspnSummarySource {
  const _NoSummary();

  @override
  Future<EspnSummaryDto> fetchSummary(String leagueId, String eventId) async =>
      EspnSummaryDto.fromJson({});
}

Future<void> _pumpScreen(
  WidgetTester tester,
  EspnDataSource source, {
  List<Match>? nextRound,
}) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [
        espnDataSourceProvider.overrideWithValue(source),
        espnSummarySourceProvider.overrideWithValue(const _NoSummary()),
        if (nextRound != null) ...[
          nextRoundProvider.overrideWithValue(AsyncData(nextRound)),
          // Jeudi 10/12/2026 à Paris.
          clockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 10, 19)),
        ],
      ],
      child: const MaterialApp(home: Scaffold(body: MatchesScreen())),
    ),
  );
}

void main() {
  testWidgets('Affiche une roue pendant le chargement', (tester) async {
    await _pumpScreen(tester, const StuckDataSource());

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('Affiche les matchs une fois chargés', (tester) async {
    // Lecture disque hors du temps simulé des tests widget, puis source en
    // mémoire : le chargement ne dépend plus que de microtâches.
    const files = FixtureDataSource(
      scoreboardFile: 'scoreboard_top14_2026-09-20.json',
      standingsFile: 'standings_top14_2027.json',
    );
    final source = (await tester.runAsync(
      () async => MemoryDataSource(
        await files.fetchScoreboard(fixtureLeague, DateTime(0)),
        await files.fetchStandings(fixtureLeague, 0),
      ),
    ))!;

    await _pumpScreen(tester, source);
    await tester.pump();

    expect(find.byType(MatchTile), findsWidgets);
  });

  testWidgets('un appui sur un match ouvre sa page', (tester) async {
    const files = FixtureDataSource(
      scoreboardFile: 'scoreboard_top14_2026-09-20.json',
      standingsFile: 'standings_top14_2027.json',
    );
    final source = (await tester.runAsync(
      () async => MemoryDataSource(
        await files.fetchScoreboard(fixtureLeague, DateTime(0)),
        await files.fetchStandings(fixtureLeague, 0),
      ),
    ))!;
    await _pumpScreen(tester, source);
    await tester.pump();

    await tester.tap(find.byType(MatchTile).first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(MatchPage), findsOneWidget);
  });

  testWidgets('Annonce un jour sans match', (tester) async {
    final standings = (await tester.runAsync(
      () => const FixtureDataSource(
        scoreboardFile: '',
        standingsFile: 'standings_top14_2027.json',
      ).fetchStandings(fixtureLeague, 0),
    ))!;
    final emptyDay = EspnScoreboardDto.fromJson({'events': <Object>[]});

    await _pumpScreen(tester, MemoryDataSource(emptyDay, standings));
    await tester.pump();

    expect(find.text('Pas de match aujourd’hui.'), findsOneWidget);
    expect(find.byType(MatchTile), findsNothing);
  });

  testWidgets('Sans match aujourd’hui, montre la prochaine journée', (
    tester,
  ) async {
    final standings = (await tester.runAsync(
      () => const FixtureDataSource(
        scoreboardFile: '',
        standingsFile: 'standings_top14_2027.json',
      ).fetchStandings(fixtureLeague, 0),
    ))!;
    final emptyDay = EspnScoreboardDto.fromJson({'events': <Object>[]});
    Match match(String id, DateTime kickoffUtc, String home, String away) =>
        Match(
          id: id,
          competition: top14,
          kickoffUtc: kickoffUtc,
          status: MatchStatus.planned,
          homeTeam: Team(id: home, name: home, shortName: 'H$id'),
          awayTeam: Team(id: away, name: away, shortName: 'A$id'),
        );

    await _pumpScreen(
      tester,
      MemoryDataSource(emptyDay, standings),
      nextRound: [
        // Samedi 12 à 16 h 35 et dimanche 13 à 21 h, heure de Paris.
        match(
          '1',
          DateTime.utc(2026, 12, 12, 15, 35),
          'RC Toulon',
          'Racing 92',
        ),
        match('2', DateTime.utc(2026, 12, 13, 20), 'Castres', 'Pau'),
      ],
    );
    await tester.pump();

    expect(find.byType(MatchTile), findsNWidgets(2));
    expect(find.text('sam. 12'), findsOneWidget);
    expect(find.text('dim. 13'), findsOneWidget);
    expect(find.text('16:35'), findsOneWidget);
    expect(find.text('Pas de match aujourd’hui.'), findsNothing);
  });

  group('nom de la compétition sur les cartes', () {
    Match match(String id, Competition competition) => Match(
      id: id,
      competition: competition,
      kickoffUtc: DateTime.utc(2026, 12, 12, 15, 35),
      status: MatchStatus.planned,
      homeTeam: Team(id: 'h$id', name: 'H$id', shortName: 'H$id'),
      awayTeam: Team(id: 'a$id', name: 'A$id', shortName: 'A$id'),
    );

    Future<void> pumpRound(WidgetTester tester, List<Match> round) async {
      await _pumpScreen(
        tester,
        const MemoryDataSource(
          EspnScoreboardDto(events: []),
          EspnStandingsDto(children: []),
        ),
        nextRound: round,
      );
      await tester.pump();
    }

    testWidgets('affiché quand les compétitions se mélangent', (tester) async {
      await pumpRound(tester, [
        match('1', top14),
        match('2', competitionById('271937')!),
      ]);

      expect(find.text('TOP 14'), findsOneWidget);
      expect(find.text('CHAMPIONS CUP'), findsOneWidget);
    });

    testWidgets('caché pour une seule compétition', (tester) async {
      await pumpRound(tester, [match('1', top14), match('2', top14)]);

      expect(find.text('TOP 14'), findsNothing);
    });
  });

  group('matchesTitleProvider', () {
    final nowUtc = DateTime.utc(2026, 12, 10, 19);
    final saturday = Match(
      id: '1',
      competition: top14,
      kickoffUtc: DateTime.utc(2026, 12, 12, 15, 35),
      status: MatchStatus.planned,
      homeTeam: const Team(id: '1', name: 'A', shortName: 'A'),
      awayTeam: const Team(id: '2', name: 'B', shortName: 'B'),
    );

    /// Le titre quand les matchs du jour sont ce que rend [today].
    Future<String> titleWith(
      Future<List<Match>> Function() today,
      List<Match> round,
    ) async {
      final container = ProviderContainer.test(
        overrides: [
          matchesProvider.overrideWith(() => _FixedMatches(today)),
          nextRoundProvider.overrideWithValue(AsyncData(round)),
          clockProvider.overrideWithValue(() => nowUtc),
        ],
      );
      container.listen(matchesProvider, (_, _) {});
      await pumpEventQueue();
      return container.read(matchesTitleProvider);
    }

    test('« Matchs du jour » quand il y en a', () async {
      expect(
        await titleWith(() async => [saturday], [saturday]),
        'Matchs du jour',
      );
    });

    test('la prochaine journée et son jour quand il n’y en a pas', () async {
      expect(
        await titleWith(() async => [], [saturday]),
        'Prochaine journée · Samedi 12 décembre',
      );
    });

    test('« Matchs du jour » sans prochaine journée connue', () async {
      expect(await titleWith(() async => [], []), 'Matchs du jour');
    });

    test('« Matchs du jour » pendant le chargement ou une panne', () async {
      expect(
        await titleWith(() => Completer<List<Match>>().future, [saturday]),
        'Matchs du jour',
      );
      expect(
        await titleWith(() => Future.error(Exception('réseau')), [saturday]),
        'Matchs du jour',
      );
    });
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
}

/// Matchs du jour imposés par le test.
class _FixedMatches extends MatchesNotifier {
  _FixedMatches(this._today);

  final Future<List<Match>> Function() _today;

  @override
  Future<List<Match>> build() => _today();
}
