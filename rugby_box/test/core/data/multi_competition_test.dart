import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/data/espn/espn_data_source.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';
import 'package:rugby_box/core/data/multi_competition.dart';
import 'package:rugby_box/core/data/rugby_repository.dart';
import 'package:rugby_box/core/domain/competition.dart';

import '../../support/fixture_data_source.dart';

/// Source dont le scoreboard lève [error].
class const _BrokenSource(final Object error) implements EspnDataSource {
  @override
  Future<EspnScoreboardDto> fetchScoreboard(String leagueId, DateTime day) =>
      Future.error(error);

  @override
  Future<EspnStandingsDto> fetchStandings(String leagueId, int season) =>
      Future.error(error);
}

void main() {
  final day = DateTime.utc(2026, 9, 26);
  final champions = competitionById('271937')!;

  RugbyRepository repo(Competition competition, String scoreboard) =>
      RugbyRepository(
        competition: competition,
        dataSource: FixtureDataSource(
          scoreboardFile: scoreboard,
          standingsFile: 'standings_top14_2027.json',
          league: null,
        ),
      );

  RugbyRepository broken(Competition competition, Object error) =>
      RugbyRepository(
        competition: competition,
        dataSource: _BrokenSource(error),
      );

  group('fetchMatchesOfAll', () {
    test('sans compétition : aucun match', () async {
      expect(await fetchMatchesOfAll(const [], day), isEmpty);
    });

    test('réunit les compétitions, triées par coup d’envoi', () async {
      final matches = await fetchMatchesOfAll([
        repo(champions, 'scoreboard_top14_2026-09-26.json'), // 6, le 26
        repo(top14, 'scoreboard_top14_2026-09-20.json'), // 1, le 20
      ], day);

      expect(matches, hasLength(7));
      expect(matches.first.competition, top14);
      final kickoffs = matches.map((m) => m.kickoffUtc).toList();
      expect(kickoffs, [...kickoffs]..sort());
    });

    test('même coup d’envoi : l’ordre des compétitions, puis d’ESPN', () async {
      final alone = await repo(
        top14,
        'scoreboard_top14_2026-09-26.json',
      ).fetchMatches(day);

      final matches = await fetchMatchesOfAll([
        repo(top14, 'scoreboard_top14_2026-09-26.json'),
        repo(champions, 'scoreboard_top14_2026-09-26.json'),
      ], day);

      // Chaque créneau : d'abord les matchs du Top 14, dans l'ordre d'ESPN.
      for (final kickoff in alone.map((m) => m.kickoffUtc).toSet()) {
        final slot = matches.where((m) => m.kickoffUtc == kickoff).toList();
        final espnOrder = alone.where((m) => m.kickoffUtc == kickoff);
        expect(slot.map((m) => (m.competition.id, m.id)), [
          for (final m in espnOrder) (top14.id, m.id),
          for (final m in espnOrder) (champions.id, m.id),
        ]);
      }
    });

    test('l’ordre tient aussi sur une longue liste (plus de 32)', () async {
      // Au-delà de 32 éléments, `sort` de Dart n'est plus un tri par
      // insertion : sans départage explicite, l'ordre se mélangerait.
      final competitions = allCompetitions.take(6).toList();
      final alone = await repo(
        top14,
        'scoreboard_top14_2026-09-26.json',
      ).fetchMatches(day);

      final matches = await fetchMatchesOfAll([
        for (final competition in competitions)
          repo(competition, 'scoreboard_top14_2026-09-26.json'),
      ], day);

      expect(matches, hasLength(alone.length * 6));
      final kickoffs = {for (final m in alone) m.kickoffUtc}.toList()..sort();
      expect(matches.map((m) => (m.kickoffUtc, m.competition.id, m.id)), [
        for (final kickoff in kickoffs)
          for (final competition in competitions)
            for (final m in alone)
              if (m.kickoffUtc == kickoff) (kickoff, competition.id, m.id),
      ]);
    });

    test('une compétition en panne n’empêche pas les autres', () async {
      final records = <LogRecord>[];
      final subscription = Logger.root.onRecord.listen(records.add);
      addTearDown(subscription.cancel);

      final matches = await fetchMatchesOfAll([
        broken(champions, Exception('ESPN injoignable')),
        repo(top14, 'scoreboard_top14_2026-09-20.json'),
      ], day);

      expect(matches, hasLength(1));
      final record = records.singleWhere((r) => r.loggerName == 'Competitions');
      expect(record.level, Level.WARNING);
      expect(record.message, contains('Champions Cup'));
      expect(record.error, isA<Exception>());
    });

    test('toutes en panne : la première erreur remonte', () async {
      final first = Exception('première');

      await expectLater(
        fetchMatchesOfAll([
          broken(top14, first),
          broken(champions, Exception('seconde')),
        ], day),
        throwsA(same(first)),
      );
    });

    test('un bug (Error) remonte même si une autre répond', () async {
      await expectLater(
        fetchMatchesOfAll([
          broken(champions, StateError('bug')),
          repo(top14, 'scoreboard_top14_2026-09-20.json'),
        ], day),
        throwsA(isA<StateError>()),
      );
    });
  });
}
