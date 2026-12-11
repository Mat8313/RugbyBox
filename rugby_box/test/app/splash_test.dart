import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:rugby_box/app/splash.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/data/espn/http_espn_data_source.dart';
import 'package:rugby_box/core/domain/competition.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/standing_row.dart';
import 'package:rugby_box/core/network/wifi_setup.dart';
import 'package:rugby_box/core/time/paris_time.dart';
import 'package:rugby_box/features/fixtures/presentation/matches_notifier.dart';
import 'package:rugby_box/features/fixtures/presentation/upcoming_matches_notifier.dart';
import 'package:rugby_box/features/settings/domain/settings.dart';
import 'package:rugby_box/features/settings/presentation/settings_notifier.dart';
import 'package:rugby_box/features/standings/presentation/standings_notifier.dart';

/// Le « tout est chargé » des tests, qu'on bascule à la main.
final _loaded = NotifierProvider<_Loaded, bool>(_Loaded.new);

class _Loaded extends Notifier<bool> {
  @override
  bool build() => false;

  void done() => state = true;
}

class _Matches extends MatchesNotifier {
  _Matches({required this.ready});

  final bool ready;

  @override
  Future<List<Match>> build() =>
      ready ? Future.value(const []) : Completer<List<Match>>().future;
}

class _Upcoming extends UpcomingMatchesNotifier {
  _Upcoming({required this.ready});

  final bool ready;

  @override
  Future<List<Match>> build() =>
      ready ? Future.value(const []) : Completer<List<Match>>().future;
}

class _FailingMatches extends MatchesNotifier {
  _FailingMatches(this.error);

  final Object error;

  @override
  Future<List<Match>> build() => Future.error(error);
}

class _Standings extends StandingsNotifier {
  _Standings(super.competition, {required this.ready});

  final bool ready;

  @override
  Future<List<StandingRow>> build() =>
      ready ? Future.value(const []) : Completer<List<StandingRow>>().future;
}

const top14Id = '270559';
const challengeCupId = '272073';
final _challengeCup = allCompetitions.firstWhere(
  (competition) => competition.id == challengeCupId,
);

/// Une erreur en attente de réessai, comme Riverpod 3 la montre : un
/// AsyncLoading qui porte l'erreur.
AsyncValue<int> _retrying(Object error) {
  const loading = AsyncLoading<int>();
  // ignore: invalid_use_of_internal_member, c'est ce que fait Riverpod
  return loading.copyWithPrevious(AsyncError<int>(error, StackTrace.empty));
}

void main() {
  group('startupLoadedProvider', () {
    Future<bool> loaded({
      bool matches = true,
      bool upcoming = true,
      List<Competition> pages = const [top14],
      Set<String> readyStandings = const {top14Id},
    }) async {
      final container = ProviderContainer.test(
        overrides: [
          matchesProvider.overrideWith(() => _Matches(ready: matches)),
          upcomingMatchesProvider.overrideWith(
            () => _Upcoming(ready: upcoming),
          ),
          standingsCompetitionsProvider.overrideWithValue(pages),
          for (final competition in allCompetitions)
            standingsProvider(competition).overrideWith(
              () => _Standings(
                competition,
                ready: readyStandings.contains(competition.id),
              ),
            ),
        ],
      );
      container.listen(startupLoadedProvider, (_, _) {});
      // On attend ce qui doit finir, pas une durée : un délai fixe rend le
      // test instable quand la suite complète charge la machine.
      if (matches) await container.read(matchesProvider.future);
      if (upcoming) await container.read(upcomingMatchesProvider.future);
      for (final competition in pages) {
        if (readyStandings.contains(competition.id)) {
          await container.read(standingsProvider(competition).future);
        }
      }
      return container.read(startupLoadedProvider);
    }

    test('vrai quand tout est là', () async {
      expect(await loaded(), isTrue);
    });

    test('attend les matchs du jour', () async {
      expect(await loaded(matches: false), isFalse);
    });

    test(
      'attend les matchs des jours suivants (favori, prochaine journée)',
      () async {
        expect(await loaded(upcoming: false), isFalse);
      },
    );

    test(
      'attend le classement de chaque page, pas seulement le Top 14',
      () async {
        final pages = [top14, _challengeCup];
        expect(await loaded(pages: pages), isFalse);
        expect(
          await loaded(pages: pages, readyStandings: {top14Id, challengeCupId}),
          isTrue,
        );
      },
    );

    test(
      'premier démarrage : rien à attendre, le parcours s’affiche',
      () async {
        // Sans Wi-Fi au déballage, attendre les données bloquerait 45 s.
        final container = ProviderContainer.test(
          overrides: [
            initialSettingsProvider.overrideWithValue(
              const Settings(setupDone: false),
            ),
            matchesProvider.overrideWith(() => _Matches(ready: false)),
            upcomingMatchesProvider.overrideWith(() => _Upcoming(ready: false)),
          ],
        );
        expect(container.read(startupLoadedProvider), isTrue);
      },
    );

    group('matchs du jour en échec', () {
      Future<bool> failing(Object error) async {
        final container = ProviderContainer.test(
          overrides: [
            matchesProvider.overrideWith(() => _FailingMatches(error)),
            upcomingMatchesProvider.overrideWith(() => _Upcoming(ready: true)),
            standingsCompetitionsProvider.overrideWithValue(const [top14]),
            standingsProvider(top14)
                .overrideWith(() => _Standings(top14, ready: true)),
          ],
        );
        container.listen(startupLoadedProvider, (_, _) {});
        await container.read(upcomingMatchesProvider.future);
        await container.read(standingsProvider(top14).future);
        await pumpEventQueue();
        return container.read(startupLoadedProvider);
      }

      test('heure pas encore synchronisée : on attend', () async {
        final error = ClockNotSyncedException(DateTime.utc(2026, 12, 11));
        expect(await failing(error), isFalse);
      });

      test('vraie panne (réponse ESPN illisible) : on n’attend pas', () async {
        expect(await failing(const FormatException('JSON')), isTrue);
      });
    });
  });

  group('isTransientStartupError', () {
    test('passagères au démarrage : heure, réseau, délai', () {
      expect(
        isTransientStartupError(ClockNotSyncedException(DateTime.utc(2026))),
        isTrue,
      );
      expect(isTransientStartupError(http.ClientException('DNS')), isTrue);
      expect(isTransientStartupError(TimeoutException('10 s')), isTrue);
    });

    test('définitives : ESPN répond mal, ou un bug', () {
      expect(isTransientStartupError(const FormatException('JSON')), isFalse);
      expect(
        isTransientStartupError(EspnHttpException(500, Uri.parse('x:'))),
        isFalse,
      );
      expect(isTransientStartupError(StateError('bug')), isFalse);
    });
  });

  group('isSettled', () {
    test('une valeur : chargement terminé', () {
      expect(isSettled(const AsyncData(1)), isTrue);
      expect(isSettled(const AsyncLoading<int>()), isFalse);
    });

    test('une vraie panne aussi : on ne l’attend pas', () {
      expect(isSettled(const AsyncError<int>('x', StackTrace.empty)), isTrue);
      // Riverpod 3 : un réessai est un AsyncLoading qui porte l'erreur.
      expect(isSettled(_retrying(const FormatException('JSON'))), isTrue);
    });

    test('une erreur passagère, non : elle va se régler', () {
      final clock = ClockNotSyncedException(DateTime.utc(2026));
      expect(isSettled(AsyncError<int>(clock, StackTrace.empty)), isFalse);
      expect(isSettled(_retrying(http.ClientException('DNS'))), isFalse);
    });
  });

  test('2,5 s au moins, 45 s au plus', () {
    const timing = SplashTiming();
    expect(timing.minimum, const Duration(milliseconds: 2500));
    expect(timing.maximum, const Duration(seconds: 45));
  });

  test('jamais plus longtemps que le délai de la page Wi-Fi', () {
    // Le logo passe devant la page Wi-Fi : plus long, il cacherait le QR.
    final container = ProviderContainer.test(
      overrides: [
        wifiSetupGraceProvider.overrideWithValue(const Duration(seconds: 30)),
      ],
    );
    expect(
      container.read(splashTimingProvider).maximum,
      const Duration(seconds: 30),
    );
  });

  test('absent par défaut (tests, web) : rien n’est retardé', () {
    expect(ProviderContainer.test().read(splashVisibleProvider), isFalse);
  });

  group('SplashNotifier activé', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer.test(
        overrides: [
          splashVisibleProvider.overrideWith(
            () => SplashNotifier(enabled: true),
          ),
          startupLoadedProvider.overrideWith((ref) => ref.watch(_loaded)),
          splashTimingProvider.overrideWithValue(
            const SplashTiming(
              minimum: Duration(milliseconds: 50),
              maximum: Duration(milliseconds: 200),
            ),
          ),
        ],
      );
      container.listen(splashVisibleProvider, (_, _) {});
    });

    bool visible() => container.read(splashVisibleProvider);
    Future<void> wait(int ms) =>
        Future<void>.delayed(Duration(milliseconds: ms));

    test('visible au démarrage', () {
      expect(visible(), isTrue);
    });

    test('reste le temps minimum même si tout est déjà chargé', () async {
      container.read(_loaded.notifier).done();
      await wait(20);
      expect(visible(), isTrue);

      await wait(60);
      expect(visible(), isFalse);
    });

    test('après le minimum, part dès que tout est chargé', () async {
      await wait(80);
      expect(visible(), isTrue);

      container.read(_loaded.notifier).done();
      await wait(1);
      expect(visible(), isFalse);
    });

    test('part au bout du maximum, même sans données', () async {
      await wait(150);
      expect(visible(), isTrue);

      await wait(100);
      expect(visible(), isFalse);
    });
  });
}
