import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/app/splash.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/standing_row.dart';
import 'package:rugby_box/features/fixtures/presentation/matches_notifier.dart';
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

class _Standings extends StandingsNotifier {
  _Standings(super.competition, {required this.ready});

  final bool ready;

  @override
  Future<List<StandingRow>> build() =>
      ready ? Future.value(const []) : Completer<List<StandingRow>>().future;
}

void main() {
  group('startupLoadedProvider', () {
    Future<bool> loaded({
      required bool matches,
      required bool standings,
    }) async {
      final container = ProviderContainer.test(
        overrides: [
          matchesProvider.overrideWith(() => _Matches(ready: matches)),
          standingsProvider(top14)
              .overrideWith(() => _Standings(top14, ready: standings)),
        ],
      );
      container.listen(startupLoadedProvider, (_, _) {});
      // On attend ce qui doit finir, pas une durée : un délai fixe rend le
      // test instable quand la suite complète charge la machine.
      if (matches) await container.read(matchesProvider.future);
      if (standings) await container.read(standingsProvider(top14).future);
      return container.read(startupLoadedProvider);
    }

    test('vrai quand les matchs et le classement sont là', () async {
      expect(await loaded(matches: true, standings: true), isTrue);
    });

    test('attend les deux', () async {
      expect(await loaded(matches: true, standings: false), isFalse);
      expect(await loaded(matches: false, standings: true), isFalse);
    });
  });

  group('isSettled', () {
    test('une valeur ou une erreur : chargement terminé', () {
      expect(isSettled(const AsyncData(1)), isTrue);
      expect(isSettled(const AsyncError<int>('x', StackTrace.empty)), isTrue);
      expect(isSettled(const AsyncLoading<int>()), isFalse);
    });

    test('une erreur en attente de réessai compte aussi', () {
      // Riverpod 3 : un réessai est un AsyncLoading qui porte l'erreur.
      const loading = AsyncLoading<int>();
      // ignore: invalid_use_of_internal_member, c'est ce que fait Riverpod
      final retrying = loading.copyWithPrevious(
        const AsyncError<int>('réseau', StackTrace.empty),
      );
      expect(isSettled(retrying), isTrue);
    });
  });

  test('2,5 s au moins, 15 s au plus', () {
    const timing = SplashTiming();
    expect(timing.minimum, const Duration(milliseconds: 2500));
    expect(timing.maximum, const Duration(seconds: 15));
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
