import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/data/rugby_repository.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/core/time/clock_sync.dart';
import 'package:rugby_box/core/time/paris_time.dart';
import 'package:rugby_box/features/fixtures/presentation/matches_notifier.dart';
import 'package:rugby_box/features/settings/domain/settings.dart';
import 'package:rugby_box/features/settings/presentation/settings_notifier.dart';

import '../../../support/fixture_data_source.dart';

void main() {
  group('retryMatches', () {
    test('relance une panne prévue', () {
      expect(
        retryMatches(0, const StandingsUnavailableException(2027)),
        isNotNull,
      );
      expect(retryMatches(0, Exception('réseau coupé')), isNotNull);
    });

    test('ne se lasse jamais d’une panne prévue', () {
      expect(retryMatches(1000, Exception('ESPN en panne')), isNotNull);
    });

    test('abandonne sur un bug', () {
      expect(retryMatches(0, StateError('null inattendu')), isNull);
    });

    test('une panne réseau attend une minute', () {
      expect(
        retryMatches(0, Exception('réseau coupé')),
        const Duration(minutes: 1),
      );
    });

    test('l’heure pas encore synchronisée : réessai rapide', () {
      // Au démarrage, NTP règle l'heure ~20 s après le lancement de l'app
      // (mesuré le 11/12) : attendre une minute retarderait les matchs.
      final error = ClockNotSyncedException(DateTime.utc(2026, 12, 11));
      expect(retryMatches(0, error), clockRetry);
      expect(retryMatches(50, error), clockRetry);
      expect(clockRetry, const Duration(seconds: 5));
    });
  });

  group('refreshDelay', () {
    final nowUtc = DateTime.utc(2026, 9, 26, 16);

    test('rafraîchit vite pendant un match en cours', () {
      final matches = [
        _match(MatchStatus.finished, nowUtc),
        _match(MatchStatus.inProgress, nowUtc),
      ];

      expect(refreshDelay(matches, nowUtc), liveRefresh);
    });

    test('se prépare quand un match commence dans moins d’une heure', () {
      final kickoff = nowUtc.add(const Duration(minutes: 40));

      expect(
        refreshDelay([_match(MatchStatus.planned, kickoff)], nowUtc),
        soonRefresh,
      );
    });

    test('attend le direct d’ESPN quand le coup d’envoi est passé', () {
      final kickoff = nowUtc.subtract(const Duration(minutes: 5));

      expect(
        refreshDelay([_match(MatchStatus.planned, kickoff)], nowUtc),
        soonRefresh,
      );
    });

    test('oublie un match jamais lancé par ESPN après trois heures', () {
      final kickoff = nowUtc.subtract(const Duration(hours: 4));

      expect(
        refreshDelay([_match(MatchStatus.planned, kickoff)], nowUtc),
        idleRefresh,
      );
    });

    test('ralentit quand le prochain match est loin', () {
      final kickoff = nowUtc.add(const Duration(hours: 3));

      expect(
        refreshDelay([_match(MatchStatus.planned, kickoff)], nowUtc),
        idleRefresh,
      );
    });

    test('ralentit sans aucun match', () {
      expect(refreshDelay([], nowUtc), idleRefresh);
    });

    test('ignore un match reporté, même à l’heure prévue', () {
      expect(
        refreshDelay([_match(MatchStatus.postponed, nowUtc)], nowUtc),
        idleRefresh,
      );
    });

    // Les bornes exactes : « moins d'une heure » et « plus de trois heures »
    // sont strictes (trous révélés par les mutants le 11/12).
    test('pile une heure avant le coup d’envoi : pas encore « bientôt »', () {
      final kickoff = nowUtc.add(soonWindow);
      expect(
        refreshDelay([_match(MatchStatus.planned, kickoff)], nowUtc),
        idleRefresh,
      );
    });

    test('pile trois heures après : déjà oublié', () {
      final kickoff = nowUtc.subtract(forgottenAfter);
      expect(
        refreshDelay([_match(MatchStatus.planned, kickoff)], nowUtc),
        idleRefresh,
      );
    });

    test('les rythmes choisis', () {
      // Les tests ci-dessus comparent aux constantes : celui-ci fixe leurs
      // valeurs, qui règlent la charge sur ESPN.
      expect(liveRefresh, const Duration(seconds: 30));
      expect(soonRefresh, const Duration(minutes: 5));
      expect(idleRefresh, const Duration(minutes: 30));
      expect(soonWindow, const Duration(hours: 1));
      expect(forgottenAfter, const Duration(hours: 3));
    });
  });

  group('MatchesNotifier', () {
    test('rend les matchs du repository', () async {
      final container = ProviderContainer.test(
        overrides: [
          espnDataSourceProvider.overrideWithValue(
            const FixtureDataSource(
              scoreboardFile: 'scoreboard_top14_2026-09-20.json',
              standingsFile: 'standings_top14_2027.json',
            ),
          ),
        ],
      );

      final matches = await container.read(matchesProvider.future);

      expect(matches, isNotEmpty);
      expect(container.read(matchesProvider).hasValue, isTrue);
    });

    test('réunit les compétitions suivies, et suit le réglage', () async {
      final container = ProviderContainer.test(
        overrides: [
          espnDataSourceProvider.overrideWithValue(
            const FixtureDataSource(
              scoreboardFile: 'scoreboard_top14_2026-09-20.json',
              standingsFile: 'standings_top14_2027.json',
              league: null, // même match pour chaque ligue
            ),
          ),
          initialSettingsProvider.overrideWithValue(
            const Settings(followedCompetitionIds: {'270559', '271937'}),
          ),
        ],
      );
      container.listen(matchesProvider, (_, _) {});

      final both = await container.read(matchesProvider.future);
      expect(both.map((m) => m.competition.id), ['270559', '271937']);

      await container
          .read(settingsProvider.notifier)
          .setCompetitionFollowed('271937', followed: false);
      final topOnly = await container.read(matchesProvider.future);

      expect(topOnly.map((m) => m.competition.id), ['270559']);
    });

    test('attend la synchro NTP, même avec une heure plausible', () async {
      final container = ProviderContainer.test(
        overrides: [
          espnDataSourceProvider.overrideWithValue(
            const FixtureDataSource(
              scoreboardFile: 'scoreboard_top14_2026-09-20.json',
              standingsFile: 'standings_top14_2027.json',
            ),
          ),
          clockSyncCheckProvider.overrideWithValue(() => false),
        ],
      );
      container.listen(matchesProvider, (_, _) {});

      while (!container.read(matchesProvider).hasError) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }

      expect(
        container.read(matchesProvider).error,
        isA<ClockNotSyncedException>(),
      );
    });
  });
}

/// Un match minimal : seuls [status] et [kickoffUtc] comptent pour le rythme.
Match _match(MatchStatus status, DateTime kickoffUtc) => Match(
  id: '1',
  competition: top14,
  kickoffUtc: kickoffUtc,
  status: status,
  homeTeam: const Team(id: '25986', name: 'RC Toulon', shortName: 'RCT'),
  awayTeam: const Team(id: '1', name: 'Vannes', shortName: 'VAN'),
);
