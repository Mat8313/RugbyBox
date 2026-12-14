import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/data/rugby_repository.dart';
import 'package:rugby_box/core/domain/competition.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/core/time/clock_sync.dart';
import 'package:rugby_box/core/time/paris_time.dart';
import 'package:rugby_box/features/favorite/presentation/favorite_providers.dart';
import 'package:rugby_box/features/fixtures/presentation/upcoming_matches_notifier.dart';
import 'package:rugby_box/features/settings/domain/settings.dart';
import 'package:rugby_box/features/settings/presentation/settings_notifier.dart';

import '../../../support/daily_data_source.dart';
import '../../../support/demo_switch.dart';

void main() {
  group('nextRoundsProvider', _nextRoundsTests);

  /// Jeudi 10/12/2026, 23 h 30 à Paris : encore le 10 à Paris, déjà le 10
  /// en UTC aussi (22 h 30). Le lendemain à Paris est le 11.
  final nowUtc = DateTime.utc(2026, 12, 10, 22, 30);

  late DailyDataSource source;

  ProviderContainer containerAt(DateTime now, {bool synced = true}) =>
      ProviderContainer.test(
        overrides: [
          espnDataSourceProvider.overrideWithValue(source),
          clockProvider.overrideWithValue(() => now),
          clockSyncCheckProvider.overrideWithValue(() => synced),
        ],
      );

  setUp(() {
    source = DailyDataSource(
      scoreboardFileByDay: {
        DateTime.utc(2026, 12, 12): 'scoreboard_top14_2026-09-20.json',
        DateTime.utc(2026, 12, 13): 'scoreboard_top14_2026-09-26.json',
      },
      standingsFile: 'standings_top14_2027.json',
    );
  });

  group('fin de la visite guidée', () {
    test('le prochain match du favori oublie celui de la démo', () async {
      final gate = Completer<void>();
      // ESPN : seulement la journée du 12, sans Toulon – Vannes.
      final espn = DailyDataSource(
        scoreboardFileByDay: {
          DateTime.utc(2026, 12, 12): 'scoreboard_top14_2026-09-20.json',
        },
        standingsFile: 'standings_top14_2027.json',
      );
      final demo = DailyDataSource(
        // Toulon – Vannes, le favori par défaut joue.
        scoreboardFileByDay: {
          DateTime.utc(2026, 12, 13): 'scoreboard_top14_2026-09-26.json',
        },
        standingsFile: 'standings_top14_2027.json',
      );
      final container = ProviderContainer.test(
        overrides: [
          espnDataSourceProvider.overrideWithValue(
            GatedDataSource(espn, gate.future),
          ),
          demoSourcesWhileSwitchedOn(demo),
          clockProvider.overrideWithValue(() => nowUtc),
          clockSyncCheckProvider.overrideWithValue(() => true),
        ],
      );
      container.listen(nextFavoriteMatchProvider, (_, _) {});
      await container.read(upcomingMatchesProvider.future);
      final demoMatch = container.read(nextFavoriteMatchProvider);
      expect(demoMatch, isNotNull);

      container.read(demoSwitchProvider.notifier).end();
      await Future<void>.delayed(Duration.zero);

      // ESPN n'a pas encore répondu : pas de match plutôt que celui de la
      // démo.
      expect(container.read(nextFavoriteMatchProvider), isNull);

      gate.complete();
      await container.read(upcomingMatchesProvider.future);
      expect(
        container.read(nextFavoriteMatchProvider)?.id,
        isNot(demoMatch!.id),
      );
    });
  });

  group('UpcomingMatchesNotifier', () {
    test(
      'demande les 14 jours qui suivent aujourd’hui, dans l’ordre',
      () async {
        final container = containerAt(nowUtc);

        await container.read(upcomingMatchesProvider.future);

        expect(source.requestedDays, [
          for (var day = 11; day <= 24; day++) DateTime.utc(2026, 12, day),
        ]);
      },
    );

    test('voit par-dessus un week-end européen (journée à J+9)', () async {
      // Vu le 10/12/2026 : coupes d'Europe les 12-13, Top 14 le 19.
      source = DailyDataSource(
        scoreboardFileByDay: {
          DateTime.utc(2026, 12, 19): 'scoreboard_top14_2026-09-20.json',
        },
        standingsFile: 'standings_top14_2027.json',
      );
      final container = containerAt(nowUtc);

      final matches = await container.read(upcomingMatchesProvider.future);

      expect(matches, isNotEmpty);
    });

    test('compte les jours à partir d’aujourd’hui à Paris', () async {
      // 23 h 30 UTC le 10 = 0 h 30 le 11 à Paris : on part du 12.
      final container = containerAt(DateTime.utc(2026, 12, 10, 23, 30));

      await container.read(upcomingMatchesProvider.future);

      expect(source.requestedDays.first, DateTime.utc(2026, 12, 12));
    });

    test('met bout à bout les matchs de chaque jour, du plus proche au '
        'plus lointain', () async {
      final container = containerAt(nowUtc);

      final matches = await container.read(upcomingMatchesProvider.future);

      final firstDay = await _matchesOf(source, 'scoreboard_top14_2026-09-20');
      final secondDay = await _matchesOf(source, 'scoreboard_top14_2026-09-26');
      expect(matches.map((match) => match.id), [...firstDay, ...secondDay]);
    });

    test('ne demande rien tant que l’horloge n’est pas à l’heure', () async {
      final container = containerAt(DateTime.utc(2025, 1, 1));
      final states = <AsyncValue<Object?>>[];
      container.listen(
        upcomingMatchesProvider,
        (_, next) => states.add(next),
        fireImmediately: true,
      );

      while (!states.last.hasError) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }

      expect(states.last.error, isA<ClockNotSyncedException>());
      expect(source.requestedDays, isEmpty);
    });

    test('attend la synchro NTP, même avec une heure plausible', () async {
      final container = containerAt(nowUtc, synced: false);
      container.listen(upcomingMatchesProvider, (_, _) {});

      while (!container.read(upcomingMatchesProvider).hasError) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }

      expect(source.requestedDays, isEmpty);
    });
  });
}

/// Les ids des matchs que le repository garde dans le fichier [name], vus
/// à travers un repository neuf (même filtre que dans le notifier).
Future<List<String>> _matchesOf(DailyDataSource source, String name) async {
  final single = DailyDataSource(
    scoreboardFileByDay: {DateTime.utc(2026, 1, 1): '$name.json'},
    standingsFile: 'standings_top14_2027.json',
  );
  final repository = RugbyRepository(dataSource: single, competition: top14);
  final matches = await repository.fetchMatches(DateTime.utc(2026, 1, 1));
  return [for (final match in matches) match.id];
}

class _FixedUpcoming extends UpcomingMatchesNotifier {
  _FixedUpcoming(this.matches);

  final List<Match> matches;

  @override
  Future<List<Match>> build() async => matches;
}

void _nextRoundsTests() {
  final champions = competitionById('271937')!;
  Match game(String id, Competition competition, String home) => Match(
    id: id,
    competition: competition,
    kickoffUtc: DateTime.utc(2026, 12, 12, 15),
    status: MatchStatus.planned,
    homeTeam: Team(id: home, name: home, shortName: home),
    awayTeam: const Team(id: 'x', name: 'x', shortName: 'x'),
  );

  test('suit les compétitions suivies et le favori des réglages', () async {
    final container = ProviderContainer.test(
      overrides: [
        upcomingMatchesProvider.overrideWith(
          () => _FixedUpcoming([
            game('1', champions, 'fav'),
            game('2', top14, 'h'),
          ]),
        ),
        initialSettingsProvider.overrideWithValue(
          Settings(
            favoriteTeamId: 'fav',
            followedCompetitionIds: {top14.id, champions.id},
          ),
        ),
      ],
    );
    container.listen(nextRoundsProvider, (_, _) {});
    await container.read(upcomingMatchesProvider.future);

    final next = container.read(nextRoundsProvider).value!;

    expect(next.rounds.map((r) => r.competition), [top14, champions]);
    expect(next.start, 1);
  });
}
