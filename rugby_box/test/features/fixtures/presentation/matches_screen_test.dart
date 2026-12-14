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
import 'package:rugby_box/features/fixtures/domain/next_round.dart';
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
  NextRounds? nextRounds,
}) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [
        espnDataSourceProvider.overrideWithValue(source),
        espnSummarySourceProvider.overrideWithValue(const _NoSummary()),
        if (nextRounds != null) ...[
          nextRoundsProvider.overrideWithValue(AsyncData(nextRounds)),
          // Jeudi 10/12/2026 à Paris.
          clockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 10, 19)),
        ],
      ],
      child: const MaterialApp(home: Scaffold(body: MatchesScreen())),
    ),
  );
}

/// Une seule prochaine journée, celle de la compétition de ses matchs.
NextRounds _single(List<Match> matches) => (
  rounds: [(competition: matches.first.competition, matches: matches)],
  start: 0,
);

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
      nextRounds: _single([
        // Samedi 12 à 16 h 35 et dimanche 13 à 21 h, heure de Paris.
        match(
          '1',
          DateTime.utc(2026, 12, 12, 15, 35),
          'RC Toulon',
          'Racing 92',
        ),
        match('2', DateTime.utc(2026, 12, 13, 20), 'Castres', 'Pau'),
      ]),
    );
    await tester.pump();

    expect(find.byType(MatchTile), findsNWidgets(2));
    expect(find.text('sam. 12'), findsOneWidget);
    expect(find.text('dim. 13'), findsOneWidget);
    expect(find.text('16:35'), findsOneWidget);
    expect(find.text('Pas de match aujourd’hui.'), findsNothing);
  });

  group('une journée par compétition', () {
    final champions = competitionById('271937')!;

    Match match(String id, Competition competition) => Match(
      id: id,
      competition: competition,
      kickoffUtc: DateTime.utc(2026, 12, 12, 15, 35),
      status: MatchStatus.planned,
      homeTeam: Team(id: 'h$id', name: 'Hôte $id', shortName: 'H$id'),
      awayTeam: Team(id: 'a$id', name: 'A$id', shortName: 'A$id'),
    );

    Future<void> pumpRounds(WidgetTester tester, NextRounds rounds) async {
      await _pumpScreen(
        tester,
        const MemoryDataSource(
          EspnScoreboardDto(events: []),
          EspnStandingsDto(children: []),
        ),
        nextRounds: rounds,
      );
      await tester.pump();
    }

    NextRounds both({int start = 0}) => (
      rounds: [
        (competition: top14, matches: [match('1', top14), match('2', top14)]),
        (competition: champions, matches: [match('3', champions)]),
      ],
      start: start,
    );

    testWidgets('un onglet par compétition', (tester) async {
      await pumpRounds(tester, both());

      expect(find.text('Top 14'), findsOneWidget);
      expect(find.text('Champions Cup'), findsOneWidget);
    });

    testWidgets('commence par la journée choisie, seule à l’écran', (
      tester,
    ) async {
      await pumpRounds(tester, both(start: 1));

      expect(find.text('Hôte 3'), findsOneWidget);
      expect(find.text('Hôte 1'), findsNothing);
    });

    testWidgets('un appui sur un onglet montre sa journée', (tester) async {
      await pumpRounds(tester, both());

      await tester.tap(find.text('Champions Cup'));
      await tester.pumpAndSettle();

      expect(find.text('Hôte 3'), findsOneWidget);
      expect(find.text('Hôte 1'), findsNothing);
    });

    testWidgets('pas de nom de compétition sur les cartes : l’onglet le dit', (
      tester,
    ) async {
      await pumpRounds(tester, both());

      expect(find.text('TOP 14'), findsNothing);
    });

    testWidgets('une seule compétition : pas d’onglet', (tester) async {
      await pumpRounds(tester, _single([match('1', top14)]));

      expect(find.text('Top 14'), findsNothing);
      expect(find.text('Hôte 1'), findsOneWidget);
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
      List<List<Match>> rounds,
    ) async {
      final container = ProviderContainer.test(
        overrides: [
          matchesProvider.overrideWith(() => _FixedMatches(today)),
          nextRoundsProvider.overrideWithValue(
            AsyncData((
              rounds: [
                for (final round in rounds)
                  (competition: round.first.competition, matches: round),
              ],
              start: 0,
            )),
          ),
          clockProvider.overrideWithValue(() => nowUtc),
        ],
      );
      container.listen(matchesProvider, (_, _) {});
      await pumpEventQueue();
      return container.read(matchesTitleProvider);
    }

    test('« Matchs du jour » quand il y en a', () async {
      expect(
        await titleWith(() async => [saturday], [
          [saturday],
        ]),
        'Matchs du jour',
      );
    });

    test('la prochaine journée et son jour quand il n’y en a pas', () async {
      expect(
        await titleWith(() async => [], [
          [saturday],
        ]),
        'Prochaine journée · Samedi 12 décembre',
      );
    });

    test('plusieurs compétitions : « Prochaines journées »', () async {
      final cup = saturday.copyWith(
        id: '2',
        competition: competitionById('271937')!,
      );
      expect(
        await titleWith(() async => [], [
          [saturday],
          [cup],
        ]),
        'Prochaines journées',
      );
    });

    test('« Matchs du jour » sans prochaine journée connue', () async {
      expect(await titleWith(() async => [], []), 'Matchs du jour');
    });

    test('« Matchs du jour » pendant le chargement ou une panne', () async {
      expect(
        await titleWith(() => Completer<List<Match>>().future, [
          [saturday],
        ]),
        'Matchs du jour',
      );
      expect(
        await titleWith(() => Future.error(Exception('réseau')), [
          [saturday],
        ]),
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
